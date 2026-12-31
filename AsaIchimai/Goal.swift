import Foundation

/// 端末が和暦設定でも年がずれないように、暦は西暦に固定する。週は月曜はじまり。
let cal: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.locale = Locale(identifier: "ja_JP")
    c.firstWeekday = 2
    return c
}()

func dayKey(_ date: Date) -> String {
    let c = cal.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
}

func daysBetween(_ a: Date, _ b: Date) -> Int {
    max(cal.dateComponents([.day], from: cal.startOfDay(for: a), to: cal.startOfDay(for: b)).day!, 0)
}

struct Pace: Codable, Hashable {
    enum Period: String, Codable, CaseIterable { case week, month }
    var times: Int
    var period: Period
    /// 決めた曜日(1が日曜)。nil なら、週のどの日でもよい。前の版の保存データには無い。
    private(set) var days: [Int]?

    /// 月曜はじまりの並び。
    static let weekdays: [(id: Int, name: String)] = [(2, "月"), (3, "火"), (4, "水"), (5, "木"), (6, "金"), (7, "土"), (1, "日")]

    init(times: Int, period: Period) { self.times = times; self.period = period }

    /// 曜日を決めたペース。回数は曜日の数になる。
    init(days: Set<Int>) {
        self.init(times: max(days.count, 1), period: .week)
        self.days = days.isEmpty ? nil : Self.weekdays.map(\.id).filter(days.contains)
    }

    var label: String {
        if let days, days.count < 7 {
            switch Set(days) {
            case [2, 3, 4, 5, 6]: return "平日"
            case [1, 7]: return "土日"
            default: return Self.weekdays.filter { days.contains($0.id) }.map(\.name).joined(separator: "・")
            }
        }
        return period == .week ? (times == 7 ? "毎日" : "週\(times)回") : "月\(times)回"
    }

    /// from から to の前日までに、予定している回数。曜日が決まっていれば、その曜日を数える。
    func expected(from: Date, to: Date) -> Double {
        let count = daysBetween(from, to)
        guard let days else { return Double(count) * perDay }
        let rest = (0..<count % 7).filter {
            days.contains(cal.component(.weekday, from: cal.date(byAdding: .day, value: $0, to: from)!))
        }
        return Double(count / 7 * days.count + rest.count)
    }

    var perDay: Double { period == .week ? Double(times) / 7 : Double(times) * 12 / 365 }
    var limit: Int { period == .week ? 7 : 10 }
}

/// 目標の期間。選ばなければ(nil)年末まで。
enum Span: String, Codable, CaseIterable {
    case days30 = "30日", months3 = "3か月"

    /// start から始めたときの、終わりの翌日。year はその目標を数える年。
    static func end(_ span: Span?, from start: Date, year: Int) -> Date {
        switch span {
        case .days30: cal.date(byAdding: .day, value: 30, to: start)!
        case .months3: cal.date(byAdding: .month, value: 3, to: start)!
        case nil: cal.date(from: DateComponents(year: year + 1, month: 1, day: 1))!
        }
    }

    /// 元日や12月から始めるなら「1年」、途中からなら「年末まで」。
    static func name(_ span: Span?, from start: Date) -> String {
        if let span { return span.rawValue }
        let c = cal.dateComponents([.month, .day], from: start)
        return c.month == 12 || (c.month == 1 && c.day == 1) ? "1年" : "年末まで"
    }
}

enum Reason: String, Codable, CaseIterable {
    case forgot = "忘れてた", busy = "時間がない", mood = "気が乗らない", sick = "体調・予定"
}

struct Goal: Identifiable, Codable {
    struct Segment: Codable { var start: Date; var pace: Pace }
    struct Log: Codable { var done: Bool; var reason: Reason? }
    enum Health { case waiting, warming, good, slow, review, great, finished }

    var id = UUID()
    var year: Int
    var title: String
    var emoji: String
    /// 見直すたびに1つ増える。過去の期間は当時のペースで数えるので、記録は無駄にならない。
    var segments: [Segment]
    var logs: [String: Log] = [:]
    var endedOn: Date?
    /// 通知の時刻(0時からの分)。nil なら設定の「いつもの時刻」。
    var time: Int?
    var span: Span?
    /// 期間が終わったあと、結果の画面を閉じたか。
    var closed: Bool?

    var pace: Pace { segments.last!.pace }
    var start: Date { segments.first!.start }
    var end: Date { endedOn ?? Span.end(span, from: start, year: year) }
    var lastDay: Date { cal.date(byAdding: .day, value: -1, to: end)! }
    /// 手放さずに、期間の終わりまで来た。
    func finished(now: Date = .now) -> Bool { endedOn == nil && end <= now }
    var doneCount: Int { logs.values.filter(\.done).count }

    /// date の前日までに、できていてほしい回数。
    func expected(before date: Date) -> Double {
        segments.indices.reduce(0) { sum, i in
            let stop = min(i + 1 < segments.count ? segments[i + 1].start : end, end, date)
            return sum + segments[i].pace.expected(from: segments[i].start, to: stop)
        }
    }

    var yearTarget: Int { max(Int(expected(before: end).rounded()), 1) }
    var yearRate: Double { min(Double(doneCount) / Double(yearTarget), 1) }

    private func doneCount(from: Date, before: Date) -> Int {
        logs.filter { $0.value.done && $0.key >= dayKey(from) && $0.key < dayKey(before) }.count
    }

    private func window(_ now: Date) -> (start: Date, days: Int) {
        let from = max(cal.date(byAdding: .day, value: -28, to: cal.startOfDay(for: now))!, segments.last!.start)
        return (from, daysBetween(from, now))
    }

    /// 直近4週間(見直し後ならそこから)の達成ペース。2週間たつまでは判定しない。
    func recentRate(now: Date = .now) -> Double? {
        let w = window(now)
        guard w.days >= 14 else { return nil }
        return Double(doneCount(from: w.start, before: now)) / max(pace.expected(from: w.start, to: now), 0.1)
    }

    func health(now: Date = .now) -> Health {
        if finished(now: now) { return .finished }
        if now < start { return .waiting }
        guard let r = recentRate(now: now) else { return .warming }
        if r >= 1.2, pace.times < pace.limit { return .great }
        return r >= 0.8 ? .good : r >= 0.5 ? .slow : .review
    }

    /// 12月に始める目標は、翌年の目標として数える。
    static func year(startingOn day: Date) -> Int {
        let c = cal.dateComponents([.year, .month], from: day)
        return c.year! + (c.month == 12 ? 1 : 0)
    }

    /// 今週・今月にできた回数。
    func periodDone(on day: Date) -> Int {
        let interval = cal.dateInterval(of: pace.period == .week ? .weekOfYear : .month, for: day)!
        return doneCount(from: interval.start, before: interval.end)
    }

    /// from から to の前日までに、できた回数と予定の回数。その間に予定が無ければ nil。
    func tally(from: Date, to: Date) -> (done: Int, target: Int)? {
        let done = doneCount(from: from, before: to), planned = expected(before: to) - expected(before: from)
        guard done > 0 || planned > 0, endedOn == nil || !logs.isEmpty else { return nil }
        return (done, max(Int(planned.rounded()), 1))
    }

    /// 今日「やった？」と聞くか。曜日を決めた目標はその曜日だけ。ほかは、今週・今月の分が終わっていれば聞かない。月の目標は日曜と月末だけ。
    func asks(on day: Date) -> Bool {
        guard day >= start, day < end, logs[dayKey(day)] == nil else { return false }
        if let days = pace.days { return days.contains(cal.component(.weekday, from: day)) }
        let unit: Calendar.Component = pace.period == .week ? .weekOfYear : .month
        let interval = cal.dateInterval(of: unit, for: day)!
        guard doneCount(from: interval.start, before: interval.end) < pace.times else { return false }
        if pace.period == .week { return true }
        return cal.component(.weekday, from: day) == 1 || daysBetween(day, interval.end) == 1
    }

    /// 答え忘れた日(新しい順)。曜日を決めた目標は3日前まで、ほかは昨日だけ。それより前は聞かない。
    func forgotten(now: Date = .now) -> [Date] {
        (1...(pace.days == nil ? 1 : 3))
            .map { cal.date(byAdding: .day, value: -$0, to: cal.startOfDay(for: now))! }
            .filter { asks(on: $0) }
    }

    /// 直近4週間でいちばん多い「できなかった理由」。
    func topReason(now: Date = .now) -> Reason? {
        let from = dayKey(window(now).start)
        let reasons = logs.filter { $0.key >= from }.compactMap(\.value.reason)
        return Dictionary(grouping: reasons, by: { $0 }).max { $0.value.count < $1.value.count }?.key
    }

    /// 実際にできているペースに合わせた、少し軽い案。曜日を決めた目標は、よくできている曜日を残す。
    func lighterPace(now: Date = .now) -> Pace? {
        if pace.times == 1 { return pace.period == .week ? Pace(times: 2, period: .month) : nil }
        let w = window(now)
        let length = pace.period == .week ? 7.0 : 365.0 / 12
        let actual = Double(doneCount(from: w.start, before: now)) / max(Double(w.days), 1) * length
        let times = min(max(Int(actual.rounded(.up)), 1), pace.times - 1)
        guard let days = pace.days else { return Pace(times: times, period: pace.period) }
        let done = (0..<w.days).map { cal.date(byAdding: .day, value: $0, to: w.start)! }
            .filter { logs[dayKey($0)]?.done == true }
            .reduce(into: [Int: Int]()) { $0[cal.component(.weekday, from: $1), default: 0] += 1 }
        let best = days.enumerated().sorted { (done[$0.element] ?? 0, -$0.offset) > (done[$1.element] ?? 0, -$1.offset) }
        return Pace(days: Set(best.prefix(times).map(\.element)))
    }
}

/// 始める日の候補。きょう、次の月曜、月末、来月の1日(12月なら元日)。同じ日は1つにまとめる。
func startChoices(from today: Date) -> [(name: String, day: Date)] {
    let today = cal.startOfDay(for: today)
    let next = cal.dateInterval(of: .month, for: today)!.end
    let monday = cal.dateInterval(of: .weekOfYear, for: today)!.end
    let all = [("きょう", today), ("次の月曜", monday), ("月末", cal.date(byAdding: .day, value: -1, to: next)!),
               (cal.component(.month, from: next) == 1 ? "元日" : "来月1日", next)]
    var seen = Set<Date>()
    // 月初が月曜と重なったら「来月1日」「元日」の名前を残す
    return all.filter { !($0.0 == "次の月曜" && $0.1 == next) && seen.insert($0.1).inserted }
}
