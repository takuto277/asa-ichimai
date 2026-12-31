import Foundation
#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif

/// アプリとウィジェットで同じ排他ロックを使い、最新のJSONを読み直してから更新する。
/// 旧版の UserDefaults の goals.v2 は初回に引き継ぎ、以後も同じ形式の写しを残す。
struct GoalStorage {
    enum Failure: Error { case lock, invalidGoals, unavailable, invalidValue }
    let directory: URL
    private var file: URL { directory.appendingPathComponent("goals.v2") }
    private var backup: URL { directory.appendingPathComponent("goals.v2.backup") }

    private func locked<T>(_ body: () throws -> T) throws -> T {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let path = directory.appendingPathComponent("goals.v2.lock").path
        let fd = open(path, O_CREAT | O_RDWR, mode_t(0o600))
        guard fd >= 0 else { throw Failure.lock }
        defer { _ = close(fd) }
        // 別プロセスが休止していても、画面を無期限に止めない。
        var acquired = false
        for _ in 0..<40 {
            if flock(fd, LOCK_EX | LOCK_NB) == 0 { acquired = true; break }
            if errno != EWOULDBLOCK && errno != EAGAIN && errno != EINTR { throw Failure.lock }
            usleep(10_000)
        }
        guard acquired else { throw Failure.lock }
        defer { _ = flock(fd, LOCK_UN) }
        return try body()
    }

    private func readFile() throws -> Data? {
        do { return try Data(contentsOf: file) }
        catch let error as CocoaError where error.code == .fileReadNoSuchFile { return nil }
    }

    static func decode(_ data: Data) throws -> [Goal] {
        let goals = try JSONDecoder().decode([Goal].self, from: data)
        guard Set(goals.map(\.id)).count == goals.count,
              goals.allSatisfy({ !$0.segments.isEmpty && $0.segments.allSatisfy { $0.pace.times > 0 } }) else {
            throw Failure.invalidGoals
        }
        return goals
    }

    /// ファイルが無い場合だけ旧版のデータを読む。壊れたJSONは空の記録で上書きしない。
    private func current(_ legacy: () throws -> Data?) throws -> (goals: [Goal]?, bytes: Data?) {
        if let bytes = try readFile() { return (try Self.decode(bytes), bytes) }
        guard let bytes = try legacy() else { return (nil, nil) }
        let goals = try Self.decode(bytes)
        try bytes.write(to: file, options: .atomic)
        return (goals, bytes)
    }

    func load(legacy: () throws -> Data?) throws -> [Goal]? {
        try locked { try current(legacy).goals }
    }

    /// 更新の全体を排他する。成功した書き込みだけを新しい記録とし、直前の正常なJSONを保全する。
    func mutate(legacy: () throws -> Data?, mirror: (Data) -> Void = { _ in },
                _ change: (inout [Goal]) -> Bool) throws -> [Goal] {
        try locked {
            let old = try current(legacy)
            var goals = old.goals ?? []
            guard change(&goals) else { return goals }
            let bytes = try JSONEncoder().encode(goals)
            _ = try Self.decode(bytes)
            if let oldBytes = old.bytes { try oldBytes.write(to: backup, options: .atomic) }
            try bytes.write(to: file, options: .atomic)
            mirror(bytes)
            return goals
        }
    }
}

extension Goal {
    /// 端末の日付と目標の期間を照合し、古い通知やウィジェットからの書き換えを防ぐ。
    func answerDay(_ key: String, now: Date = .now) -> Date? {
        let parts = key.split(separator: "-")
        guard parts.count == 3, let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              let date = cal.date(from: DateComponents(year: year, month: month, day: day)),
              dayKey(date) == key, date <= cal.startOfDay(for: now),
              daysBetween(date, now) <= 2, start <= date, date < end, endedOn == nil, closed != true else { return nil }
        return date
    }

    /// 過去2日への新規報告は、従来どおり質問のあった日だけ。
    func canAnswer(_ key: String, now: Date = .now) -> Bool {
        guard let date = answerDay(key, now: now) else { return false }
        return cal.isDate(date, inSameDayAs: now) ? canRecord(on: date) : asks(on: date)
    }

    func logState(_ key: String) -> String {
        guard let log = logs[key] else { return "none" }
        return log.done ? "done" : "missed"
    }

    /// ウィジェットに表示されていた状態が古ければ、回答を変更しない。
    mutating func applyWidgetAnswer(_ key: String, shown: String, now: Date = .now) -> Bool {
        guard answerDay(key, now: now) != nil, logState(key) == shown else { return false }
        if shown == "done" {
            logs[key] = nil
            return true
        }
        if shown == "none" {
            guard canAnswer(key, now: now) else { return false }
        } else {
            var trial = self
            trial.logs[key] = nil
            guard shown == "missed", trial.canAnswer(key, now: now) else { return false }
        }
        logs[key] = .init(done: true)
        return true
    }
}
