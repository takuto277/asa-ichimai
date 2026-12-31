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

    static func main() throws {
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
        check(answer.applyWidgetAnswer(today, shown: "none", now: now), "きょうの初回報告")
        check(!answer.applyWidgetAnswer(today, shown: "none", now: now), "古い表示からの二重操作を拒否")
        check(answer.applyWidgetAnswer(today, shown: "done", now: now), "新しい表示からの取り消し")
        answer.endedOn = now
        check(!answer.applyWidgetAnswer(today, shown: "none", now: now), "手放した目標への回答を拒否")
        answer.endedOn = nil
        answer.closed = true
        check(!answer.canAnswer(today, now: now), "結果を閉じた目標への回答を拒否")
        var monthly = Goal(year: 2027, title: "散歩", emoji: "🏃",
                           segments: [.init(start: date(2027, 2, 1), pace: Pace(times: 10, period: .month))])
        check(monthly.canAnswer("2027-02-02", now: date(2027, 2, 2)), "月の平日も当日回答可")
        check(!monthly.canAnswer("2027-02-02", now: date(2027, 2, 3)), "通知日のない過去日は催促しない")
        check(monthly.applyWidgetAnswer("2027-02-02", shown: "none", now: date(2027, 2, 2)), "月の当日ウィジェット回答")
        print("共有記録・移行・並行更新・古い回答: PASS")
    }
}
