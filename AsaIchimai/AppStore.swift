import SwiftUI
import WidgetKit

struct Settings: Codable {
    var notify = false
    var hour = 21
    var minute = 0
    /// 前の版の保存データに無いので、省略できる形にする。
    var theme: Theme?
    var buddy: Buddy?
    var light: LightStyle?
    var lightColor: LightColor?
    var photoMode: PhotoMode?
    /// ふりかえりを見た月("2027-01")。
    var reviewed: String?
    /// はじめの案内を見た。
    var guided: Bool?
}

@MainActor @Observable
final class AppStore {
    static let shared = AppStore()

    private(set) var goals: [Goal] = []
    var settings = Settings() {
        didSet {
            guard !demo else { return }
            if settingsReadIssue { storageWarning = true }
            else if settingsLoaded { saveSettings() }
        }
    }
    private var settingsLoaded = false
    private var settingsReadIssue = false
    private var goalReadIssue = false
    var storageWarning = false
    /// 見本を見せているあいだは true。何も保存せず、通知の予約も変えない。
    private var demo: Bool
    var isDemo: Bool { demo }
    #if DEBUG
    /// 見本モード。設定の「開発用」から入る。nil に戻すと、本当の記録を読み直す。
    var sample: Sample? {
        didSet {
            if let sample {
                demo = true
                goals = sample.goals
                // 写真には「いまの調子」が出ないので、年輪から始める
                if oldValue == nil, settings.light == .photo { settings.light = .rings }
            } else if oldValue != nil {
                load()
                demo = false
            }
        }
    }
    #endif
    /// 「写真」の光。選んでいなければ nil。
    private(set) var photo: PhotoLight?
    /// シートが開いている間は true。裏の景色の動きを止めて軽くする。
    var covered = false
    /// 使い方の案内を出しているあいだは true。
    private(set) var guiding = false

    func startGuide() { guiding = true }
    func endGuide() { guiding = false; settings.guided = true }

    private init() {
        #if DEBUG
        demo = ProcessInfo.processInfo.arguments.contains("-demo")
        Shared.defaults.set(ProcessInfo.processInfo.arguments.contains("-widget-sample"), forKey: "sample")
        WidgetCenter.shared.reloadAllTimelines()
        #else
        demo = false
        #endif
        if demo {
            // 画面確認用: `-guide 1` で、はじめて開いたときの案内から始める
            guiding = UserDefaults.standard.integer(forKey: "guide") > 0
            goals = guiding ? [] : Self.demoGoals()
            #if DEBUG
            // 動画の撮影用: `-days 350` で、その日数だけ続けた見本にする
            let days = UserDefaults.standard.double(forKey: "days")
            if days > 0 {
                goals = Sample(days: days).goals
                // 12月に撮っても、今年の1年として見せる
                for i in goals.indices { goals[i].year = cal.component(.year, from: goals[i].start) }
            }
            #endif
            // 画面確認用: `-light 木 -tint 金`
            settings.light = UserDefaults.standard.string(forKey: "light").flatMap(LightStyle.init)
            settings.lightColor = UserDefaults.standard.string(forKey: "tint").flatMap(LightColor.init)
            settings.photoMode = UserDefaults.standard.string(forKey: "mode").flatMap(PhotoMode.init)
            // 画面確認用: `-buddy 灯りの子`
            settings.buddy = UserDefaults.standard.string(forKey: "buddy").flatMap(Buddy.init)
            // 画面確認用: `-photo 画像のパス -light 写真`
            if let path = UserDefaults.standard.string(forKey: "photo"), let data = FileManager.default.contents(atPath: path) {
                Task {
                    guard let made = await PhotoLight.make(from: data) else { return }
                    // シミュレータは顔をうまく読めないので、Macで拾った点があれば使う
                    let spots = FileManager.default.contents(atPath: path + ".json").flatMap { try? JSONDecoder().decode([Spot].self, from: $0) }
                    photo = spots.flatMap { PhotoLight(image: made.image, spots: $0) } ?? made
                }
            }
            return
        }
        Shared.migrate()
        load()
        guiding = !goalReadIssue && goals.isEmpty && settings.guided != true
    }

    private func load() {
        photo = PhotoLight.load()
        // 読み込みに失敗したとき、初期値で元の設定を上書きしない。
        settingsLoaded = false
        settingsReadIssue = false
        do {
            if let saved: Settings = try Shared.read("settings.v1") { settings = saved }
            else { settings = Settings() }
            settingsLoaded = true
        } catch {
            settingsReadIssue = true
            storageWarning = true
        }
        do {
            if let saved = try Shared.readGoals() {
                goals = saved
            } else {
                // v2 が存在しないときだけ旧版を移行。読み込み失敗ではここに来ない。
                let migrated = Self.migrated(try Shared.read("goals.v1") ?? [])
                if migrated.isEmpty {
                    goals = []
                } else {
                    goals = try Shared.updateGoals { current in
                        guard current.isEmpty else { return false }
                        current = migrated
                        return true
                    }
                }
            }
            goalReadIssue = false
        } catch {
            goalReadIssue = true
            storageWarning = true
        }
    }

    /// ウィジェットで答えた分を読み込む。書き換えの直前にも排他下で再度読む。
    func reload() {
        guard !demo else { return }
        do {
            if let saved = try Shared.readGoals() { goals = saved }
            else {
                // v2 が無い場合も、旧版の読み取りに失敗したまま新規保存しない。
                let old: [OldGoal]? = try Shared.read("goals.v1")
                if old?.isEmpty == false || !goals.isEmpty { throw GoalStorage.Failure.invalidGoals }
            }
            goalReadIssue = false
        } catch {
            goalReadIssue = true
            storageWarning = true
        }
    }

    func retryStorage() {
        guard !demo else { return }
        storageWarning = false
        load()
        reschedule()
    }

    func reschedule() {
        guard !demo, !goalReadIssue, !settingsReadIssue else { return }
        Task { await Reminder.reschedule() }
    }

    // MARK: 目標

    var active: [Goal] { goals.filter { $0.endedOn == nil && $0.end > .now } }
    /// 今年のうちに、期間の終わりまで来た目標。
    var finished: [Goal] {
        goals.filter { $0.finished() && $0.lastDay >= cal.dateInterval(of: .year, for: .now)!.start }
    }
    /// 結果をまだ見ていない目標。年をまたいでも残す。
    var toCelebrate: [Goal] { goals.filter { $0.finished() && $0.closed != true } }
    var toAsk: [Goal] { active.filter { $0.canRecord(on: .now) } }
    var needsReview: [Goal] { active.filter { [.review, .great].contains($0.health()) } }
    /// 1年の達成率。写真の色のもどり具合に使う。
    var yearRate: Double {
        #if DEBUG
        // 画面確認用: `-rate 0.6`
        if demo, let rate = UserDefaults.standard.string(forKey: "rate").flatMap(Double.init) { return rate }
        #endif
        return goals.rate() ?? 0
    }
    var condition: Double? { goals.condition() }
    var buddy: Buddy { settings.buddy ?? .daruma }
    var growth: Growth {
        var growth = goals.growth()
        #if DEBUG
        // 画面確認用: `-lights 14`。きょう「できた」を押すと、そこから増える
        if demo, let n = UserDefaults.standard.string(forKey: "lights").flatMap(Int.init) {
            growth.lights = n + goals.filter { $0.logs[dayKey(.now)]?.done == true }.count
        }
        if let n = sample?.lights { growth.lights = n + goals.filter { $0.logs[dayKey(.now)]?.done == true }.count }
        #endif
        return growth
    }

    @discardableResult
    func add(_ new: [Goal], scheduleNotifications: Bool = true) -> Bool {
        editGoals(scheduleNotifications: scheduleNotifications) { goals in
            let ids = Set(goals.map(\.id))
            let fresh = new.filter { !ids.contains($0.id) }
            guard !fresh.isEmpty else { return false }
            goals += fresh
            return true
        }
    }

    @discardableResult
    func answer(_ id: Goal.ID, done: Bool, key: String = dayKey(.now), expectedRevision: String? = nil) -> Bool {
        editGoals { goals in
            guard let i = goals.firstIndex(where: { $0.id == id }), goals[i].canAnswer(key),
                  expectedRevision == nil || goals[i].answerRevision == expectedRevision else { return false }
            goals[i].logs[key] = Goal.Log(done: done)
            return true
        }
    }

    /// 回答を取り消す。
    func undo(_ id: Goal.ID, key: String = dayKey(.now)) {
        editGoals { goals in
            guard let i = goals.firstIndex(where: { $0.id == id }),
                  goals[i].answerDay(key) != nil, goals[i].logs[key] != nil else { return false }
            goals[i].logs[key] = nil
            return true
        }
    }

    func startToday() {
        let today = cal.startOfDay(for: .now)
        editGoals { goals in
            var changed = false
            for i in goals.indices where goals[i].start > today && goals[i].endedOn == nil {
                goals[i].segments[0].start = today
                goals[i].year = Goal.year(startingOn: today)
                changed = true
            }
            return changed
        }
    }

    /// まだ一度も答えていない目標の、始める日を変える。
    func setStart(_ id: Goal.ID, _ day: Date) {
        update(id) { goal in
            guard goal.logs.isEmpty, goal.segments.count == 1 else { return }
            goal.segments[0].start = day
            goal.year = Goal.year(startingOn: day)
        }
    }

    func setSpan(_ id: Goal.ID, _ span: Span?) {
        update(id) { goal in
            if Span.end(span, from: goal.start, year: goal.year) > .now { goal.span = span }
        }
    }

    func close(_ id: Goal.ID) { update(id) { $0.closed = true } }

    /// 終わった目標を記録として残し、同じ内容で今日から新しく始める。
    func again(_ id: Goal.ID, span: Span?) {
        let today = cal.startOfDay(for: .now)
        editGoals { goals in
            guard let i = goals.firstIndex(where: { $0.id == id }),
                  goals[i].finished(), goals[i].closed != true else { return false }
            let old = goals[i]
            goals[i].closed = true
            goals.append(Goal(year: Goal.year(startingOn: today), title: old.title, emoji: old.emoji,
                              segments: [.init(start: today, pace: old.pace)], time: old.time, span: span))
            return true
        }
    }

    /// 今日から新しいペースにする。同じペースを渡すと「このまま様子を見る」になる。
    func revise(_ id: Goal.ID, pace: Pace, title: String? = nil) {
        let today = cal.startOfDay(for: .now)
        update(id) { goal in
            if let title { goal.title = title }
            if goal.segments.last!.start >= today {
                goal.segments[goal.segments.count - 1].pace = pace
            } else {
                goal.segments.append(.init(start: today, pace: pace))
            }
        }
    }

    func setTime(_ id: Goal.ID, _ time: Int) { update(id) { $0.time = time } }

    /// その目標の通知の時刻(0時からの分)。
    func time(of goal: Goal) -> Int { goal.time ?? settings.hour * 60 + settings.minute }

    func letGo(_ id: Goal.ID) { update(id) { $0.endedOn = .now } }

    private func update(_ id: Goal.ID, _ change: (inout Goal) -> Void) {
        editGoals { goals in
            guard let i = goals.firstIndex(where: { $0.id == id }) else { return false }
            change(&goals[i])
            return true
        }
    }

    /// 全ての書き込みを最新の共有データに対する1回の取引にする。
    @discardableResult
    private func editGoals(scheduleNotifications: Bool = true, _ change: (inout [Goal]) -> Bool) -> Bool {
        if demo { return change(&goals) }
        reload()
        guard !goalReadIssue else { return false }
        do {
            var changed = false
            goals = try Shared.updateGoals { current in
                changed = change(&current)
                return changed
            }
            goalReadIssue = false
            if changed {
                WidgetCenter.shared.reloadAllTimelines()
                if scheduleNotifications { reschedule() }
            }
            return changed
        } catch {
            goalReadIssue = true
            storageWarning = true
            return false
        }
    }

    /// その日の回答のうち、できた割合。回答がなければ nil。
    func dayScore(_ key: String) -> Double? {
        let logs = goals.compactMap { $0.logs[key] }
        return logs.isEmpty ? nil : Double(logs.filter(\.done).count) / Double(logs.count)
    }

    // MARK: 月のふりかえり

    /// その月の結果。今月なら、きょうまでで数える。
    func review(of month: Date) -> [(goal: Goal, done: Int, target: Int)] {
        let interval = cal.dateInterval(of: .month, for: month)!
        let tomorrow = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: .now))!
        return goals.compactMap { goal in
            goal.tally(from: interval.start, to: min(interval.end, tomorrow)).map { (goal, $0.done, $0.target) }
        }
    }

    /// ふりかえれる月(古い順)。
    var reviewMonths: [Date] {
        guard let first = goals.map(\.start).min() else { return [] }
        var month = cal.dateInterval(of: .month, for: first)!.start, months: [Date] = []
        while month <= .now {
            if !review(of: month).isEmpty { months.append(month) }
            month = cal.date(byAdding: .month, value: 1, to: month)!
        }
        return months
    }

    func markReviewed(_ month: Date) {
        let key = String(dayKey(month).prefix(7))
        if key > settings.reviewed ?? "" { settings.reviewed = key }
    }

    /// 月の最後の日と、次の月の3日までに案内する月。1回もできていない月や、見た月は案内しない。
    var monthToReview: Date? {
        let today = cal.startOfDay(for: .now), interval = cal.dateInterval(of: .month, for: today)!
        let month: Date
        if daysBetween(today, interval.end) == 1 { month = interval.start }
        else if cal.component(.day, from: today) <= 3 { month = cal.date(byAdding: .month, value: -1, to: interval.start)! }
        else { return nil }
        guard settings.reviewed != String(dayKey(month).prefix(7)), review(of: month).contains(where: { $0.done > 0 }) else { return nil }
        return month
    }

    // MARK: 写真の光

    /// いま描ける光の形。写真を選んでいないあいだは、年輪にする。
    var light: LightStyle {
        let chosen = settings.light ?? .rings
        return chosen == .photo && photo == nil ? .rings : chosen
    }

    /// 写真を光にする。うまく読めなければ false。
    func setPhoto(_ data: Data) async -> Bool {
        guard let made = await PhotoLight.make(from: data) else { return false }
        if !demo {
            do { try made.save() } catch { return false }
        }
        photo = made
        return true
    }

    func removePhoto() {
        photo = nil
        if !demo { PhotoLight.remove() }
    }

    /// 景色に咲く花の数。休んでも減らない。
    var flowers: Int {
        goals.map(\.doneCount).reduce(0, +)
    }

    // MARK: 保存

    private func saveSettings() {
        guard !demo else { return }
        do {
            try Shared.saveSettings(settings)
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            settingsReadIssue = true
            storageWarning = true
        }
    }

    private struct OldGoal: Codable {
        var year: Int, title: String, target: Int, records: [Date]
    }

    /// 最初の版(年間の回数だけ)の目標を引き継ぐ。
    private static func migrated(_ old: [OldGoal]) -> [Goal] {
        old.map { o in
            let pace = o.target >= 52
                ? Pace(times: min(max(o.target / 52, 1), 7), period: .week)
                : Pace(times: min(max(o.target / 12, 1), 10), period: .month)
            let jan1 = cal.date(from: DateComponents(year: o.year, month: 1, day: 1))!
            let start = cal.startOfDay(for: min(jan1, o.records.min() ?? jan1))
            var goal = Goal(year: o.year, title: o.title, emoji: "🎯", segments: [.init(start: start, pace: pace)])
            for r in o.records { goal.logs[dayKey(r)] = .init(done: true) }
            return goal
        }
    }

    /// 画面確認用。`-demo` で起動したときだけ使い、保存しない。
    private static func demoGoals() -> [Goal] {
        let today = cal.startOfDay(for: .now)
        let start = cal.date(byAdding: .day, value: -120, to: today)!
        let year = cal.component(.year, from: .now)
        let specs: [(String, String, Pace, Double)] = [
            ("本を読む", "📖", Pace(times: 5, period: .week), 0.68),
            ("体を動かす", "🏃", Pace(times: 4, period: .week), 0.18),
            ("英語を10分", "🎧", Pace(times: 3, period: .week), 0.62),
        ]
        // `-finished` を付けると、3つ目は期間が終わった目標になる
        let ended = ProcessInfo.processInfo.arguments.contains("-finished")
        // `-new` を付けると、きょう始めたばかりの目標だけになる
        if ProcessInfo.processInfo.arguments.contains("-new") {
            return specs.map { Goal(year: year + 1, title: $0.0, emoji: $0.1, segments: [.init(start: today, pace: $0.2)]) }
        }
        return specs.enumerated().map { n, s in
            var goal = Goal(year: year + 1, title: s.0, emoji: s.1, segments: [.init(start: start, pace: s.2)])
            if ended, n == 2 { goal.span = .months3 }
            // `-short` を付けると、3つ目は20日前に始めた30日の目標になる
            if n == 2, ProcessInfo.processInfo.arguments.contains("-short") {
                goal.span = .days30
                goal.segments[0].start = cal.date(byAdding: .day, value: -20, to: today)!
            }
            // `-forgot` を付けると、1つ目は毎日の目標で3日分、2つ目はきのうとおとといの分を答え忘れている
            let forgot = ProcessInfo.processInfo.arguments.contains("-forgot") ? [3, 2, 0][n] : 0
            if forgot == 3 { goal.segments[0].pace = Pace(days: Set(1...7)) }
            for d in 0..<120 {
                let done = noise(d * 7 + n * 131) < s.3
                let day = cal.date(byAdding: .day, value: d, to: start)!, key = dayKey(day)
                guard day >= goal.start, day < goal.end, d < 120 - forgot else { continue }
                goal.logs[key] = .init(done: done)
            }
            return goal
        }
    }
}

/// 番号から決まる 0〜1 の乱数。毎フレーム同じ形を描くために使う。
func noise(_ i: Int) -> Double {
    let v = sin(Double(i) * 12.9898 + 4.1) * 43758.5453
    return v - v.rounded(.down)
}
