import Foundation
import Dispatch

@main
struct GoalStorageTests {
    static func check(_ condition: @autoclosure () throws -> Bool, _ message: String) rethrows {
        guard try condition() else { fatalError(message) }
    }

    static func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d))!
    }

    static func main() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = GoalStorage(directory: directory)
        let start = date(2026, 12, 31)
        let goal = Goal(year: 2027, title: "本", emoji: "📖",
                        segments: [.init(start: start, pace: Pace(times: 7, period: .week))])
        let legacy = try JSONEncoder().encode([goal])
        try check(try store.load(legacy: { legacy })?.first?.id == goal.id, "旧版 goals.v2 の移行")
        try check(try store.load(legacy: { nil })?.first?.id == goal.id, "ファイルが共有の正本")
        // 別々のロック用descriptorを使う同時更新で、両方の結果を残す。
        DispatchQueue.concurrentPerform(iterations: 12) { i in
            do {
                _ = try store.mutate(legacy: { nil }) { goals in
                    goals[0].logs[dayKey(date(2027, 1, i + 1))] = .init(done: true)
                    return true
                }
            } catch { fatalError("並行更新: \(error)") }
        }
        let all = try store.load(legacy: { nil })!
        check(all[0].doneCount == 12, "並行更新で記録を失わない")
        let backup = directory.appendingPathComponent("goals.v2.backup")
        try check(try GoalStorage.decode(Data(contentsOf: backup))[0].doneCount == 11, "上書き前の正常JSONを残す")
        // 壊れた正本を空の記録や古いUserDefaultsで上書きしない。
        let file = directory.appendingPathComponent("goals.v2")
        let corrupt = Data("壊れたJSON".utf8)
        try corrupt.write(to: file, options: .atomic)
        do {
            _ = try store.mutate(legacy: { legacy }) { $0 = []; return true }
            fatalError("壊れた正本を上書きした")
        } catch {}
        try check(try Data(contentsOf: file) == corrupt, "壊れた正本も保全")
        try check(try GoalStorage.decode(Data(contentsOf: backup))[0].doneCount == 11, "直前の正常データも保全")
        try FileManager.default.removeItem(at: file)
        do {
            _ = try store.load(legacy: { legacy })
            fatalError("正常なバックアップのある記録を古い写しに巻き戻した")
        } catch {}
        check(!FileManager.default.fileExists(atPath: file.path), "正本消失時は自動で旧版に戻さない")
        // 正本が無い初回、壊れた旧版の値からも空データを作らない。
        let fresh = GoalStorage(directory: directory.appendingPathComponent("fresh"))
        do {
            _ = try fresh.mutate(legacy: { corrupt }) { $0 = []; return true }
            fatalError("壊れた旧版を上書きした")
        } catch {}
        check(!FileManager.default.fileExists(atPath: fresh.directory.appendingPathComponent("goals.v2").path), "旧版失敗では新規保存しない")

        var answer = goal
        let now = date(2027, 1, 2), today = dayKey(now)
        check(answer.canAnswer(dayKey(date(2026, 12, 31)), now: now), "年越し2日前の報告")
        check(!answer.canAnswer("2027-01-03", now: now), "未来日不可")
        check(!answer.canAnswer("2027-02-30", now: now), "異常な日付不可")
        check(!answer.canAnswer("2026-12-30", now: now), "開始前不可")
        let revision = answer.answerRevision
        check(revision != nil && revision == answer.answerRevision, "目標の識別子は安定")
        check(answer.applyWidgetAnswer(today, shown: "none", revision: revision, now: now), "きょうの初回報告")
        check(!answer.applyWidgetAnswer(today, shown: "none", revision: revision, now: now), "古い表示からの二重操作を拒否")
        check(answer.applyWidgetAnswer(today, shown: "done", revision: revision, now: now), "新しい表示からの取り消し")
        check(!answer.applyWidgetAnswer(today, shown: "none", revision: nil, now: now), "識別子のない旧版操作を拒否")
        answer.title = "別の目標"
        check(answer.answerRevision != revision, "見直した内容は別の識別子")
        check(!answer.applyWidgetAnswer(today, shown: "none", revision: revision, now: now), "見直す前の古い操作を拒否")
        answer.endedOn = now
        check(!answer.applyWidgetAnswer(today, shown: "none", revision: answer.answerRevision, now: now), "手放した目標への回答を拒否")
        answer.endedOn = nil
        answer.closed = true
        check(!answer.canAnswer(today, now: now), "結果を閉じた目標への回答を拒否")
        var monthly = Goal(year: 2027, title: "散歩", emoji: "🏃",
                           segments: [.init(start: date(2027, 2, 1), pace: Pace(times: 10, period: .month))])
        check(monthly.canAnswer("2027-02-02", now: date(2027, 2, 2)), "月の平日も当日回答可")
        check(!monthly.canAnswer("2027-02-02", now: date(2027, 2, 3)), "通知日のない過去日は催促しない")
        check(monthly.applyWidgetAnswer("2027-02-02", shown: "none", revision: monthly.answerRevision, now: date(2027, 2, 2)), "月の当日ウィジェット回答")
        // 通知の反映中に新しい回答と設定が入っても、最新の正本に追いつく。
        struct Pref: Codable { var notify: Bool }
        let notices = GoalStorage(directory: directory.appendingPathComponent("notices"))
        let on = try JSONEncoder().encode(Pref(notify: true))
        let off = try JSONEncoder().encode(Pref(notify: false))
        let validate: (Data) throws -> Void = { _ = try JSONDecoder().decode(Pref.self, from: $0) }
        var observed: [(Int, Bool)] = []
        try await notices.reconcile(legacyGoals: { legacy }, legacySettings: { on }, validateSettings: validate) { snap in
            let enabled = try JSONDecoder().decode(Pref.self, from: snap.settingsBytes!).notify
            observed.append((snap.goals[0].doneCount, enabled))
            if observed.count == 1 {
                _ = try notices.mutate(legacy: { legacy }) { goals in
                    goals[0].logs[today] = .init(done: true)
                    return true
                }
                try notices.saveSettings(off, legacy: { on }, validate: validate)
            }
        }
        check(observed.count == 2 && observed[0].0 == 0 && observed[0].1 && observed[1].0 == 1 && !observed[1].1,
              "通知の反映中に変更があれば最新の回答・設定で再調整")
        // 再調整のための排他ロックは、通知を待っている間も別の記録更新を止めない。
        let probe = NoticeProbe()
        async let first: Void = notices.reconcile(legacyGoals: { legacy }, legacySettings: { on }, validateSettings: validate) { _ in
            await probe.enter()
            try await Task.sleep(nanoseconds: 30_000_000)
            await probe.leave()
        }
        async let second: Void = notices.reconcile(legacyGoals: { legacy }, legacySettings: { on }, validateSettings: validate) { _ in
            await probe.enter()
            try await Task.sleep(nanoseconds: 30_000_000)
            await probe.leave()
        }
        _ = try await (first, second)
        let overlapped = await probe.overlapped
        check(!overlapped, "通知センターの操作は並行しない")
        try corrupt.write(to: notices.directory.appendingPathComponent("settings.v1"), options: .atomic)
        var applied = false
        do {
            try await notices.reconcile(legacyGoals: { legacy }, legacySettings: { on }, validateSettings: validate) { _ in applied = true }
            fatalError("壊れた設定で通知を変更した")
        } catch {}
        check(!applied, "壊れた設定は初期値に戻さず通知を変更しない")
        try check(try Data(contentsOf: notices.directory.appendingPathComponent("settings.v1")) == corrupt, "壊れた設定も保全")
        print("共有記録・移行・並行更新・古い回答・通知の再調整: PASS")
    }
}

private actor NoticeProbe {
    private var inside = false
    private(set) var overlapped = false
    func enter() {
        if inside { overlapped = true }
        inside = true
    }
    func leave() { inside = false }
}
