import Foundation
import CryptoKit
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
    private var settingsFile: URL { directory.appendingPathComponent("settings.v1") }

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

    private func readFile(_ url: URL) throws -> Data? {
        do { return try Data(contentsOf: url) }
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
        if let bytes = try readFile(file) { return (try Self.decode(bytes), bytes) }
        // 一度使った正本が無い場合は、旧版の写しに黙って巻き戻さない。
        if try readFile(backup) != nil { throw Failure.invalidGoals }
        guard let bytes = try legacy() else { return (nil, nil) }
        let goals = try Self.decode(bytes)
        try bytes.write(to: file, options: .atomic)
        return (goals, bytes)
    }

    func load(legacy: () throws -> Data?) throws -> [Goal]? {
        try locked { try current(legacy).goals }
    }

    /// 設定も同じ共有ロックで最新のJSONを読み取る。壊れた旧版や正本を上書きしない。
    private func currentSettings(_ legacy: () throws -> Data?, validate: (Data) throws -> Void) throws -> Data? {
        if let bytes = try readFile(settingsFile) {
            try validate(bytes)
            return bytes
        }
        guard let bytes = try legacy() else { return nil }
        try validate(bytes)
        try bytes.write(to: settingsFile, options: .atomic)
        return bytes
    }

    func loadSettings(legacy: () throws -> Data?, validate: (Data) throws -> Void) throws -> Data? {
        try locked { try currentSettings(legacy, validate: validate) }
    }

    func saveSettings(_ bytes: Data, legacy: () throws -> Data?, validate: (Data) throws -> Void,
                      mirror: (Data) -> Void = { _ in }) throws {
        try locked {
            _ = try currentSettings(legacy, validate: validate)
            try validate(bytes)
            try bytes.write(to: settingsFile, options: .atomic)
            mirror(bytes)
        }
    }

    struct Snapshot {
        var goals: [Goal]
        var goalsBytes: Data?
        var settingsBytes: Data?

        func sameVersion(as other: Snapshot) -> Bool {
            goalsBytes == other.goalsBytes && settingsBytes == other.settingsBytes
        }
    }

    /// 通知の再調整で使う両方の記録を、同じロックの中で読む。
    func snapshot(legacyGoals: () throws -> Data?, legacySettings: () throws -> Data?,
                  validateSettings: (Data) throws -> Void) throws -> Snapshot {
        try locked {
            let state = try current(legacyGoals)
            let settings = try currentSettings(legacySettings, validate: validateSettings)
            return Snapshot(goals: state.goals ?? [], goalsBytes: state.bytes, settingsBytes: settings)
        }
    }

    /// 通知センターへの操作は別の共有ロックで直列化する。
    /// 目標の読み書きは止めず、待つ間もメインスレッドを止めない。
    func withNotificationLock<T>(_ body: () async throws -> T) async throws -> T {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let fd = open(directory.appendingPathComponent("reminders.lock").path, O_CREAT | O_RDWR, mode_t(0o600))
        guard fd >= 0 else { throw Failure.lock }
        defer { _ = close(fd) }
        var acquired = false
        for _ in 0..<400 {
            try Task.checkCancellation()
            if flock(fd, LOCK_EX | LOCK_NB) == 0 { acquired = true; break }
            if errno != EWOULDBLOCK && errno != EAGAIN && errno != EINTR { throw Failure.lock }
            try await Task.sleep(nanoseconds: 25_000_000)
        }
        guard acquired else { throw Failure.lock }
        defer { _ = flock(fd, LOCK_UN) }
        return try await body()
    }

    /// 反映中に新しい回答・設定が入ったら、古い状態で終わらず再調整する。
    func reconcile(legacyGoals: () throws -> Data?, legacySettings: () throws -> Data?,
                   validateSettings: (Data) throws -> Void,
                   apply: (Snapshot) async throws -> Void) async throws {
        try await withNotificationLock {
            var state = try snapshot(legacyGoals: legacyGoals, legacySettings: legacySettings, validateSettings: validateSettings)
            while true {
                try Task.checkCancellation()
                try await apply(state)
                let latest = try snapshot(legacyGoals: legacyGoals, legacySettings: legacySettings, validateSettings: validateSettings)
                if state.sameVersion(as: latest) { return }
                state = latest
            }
        }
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
    private struct AnswerPlan: Encodable {
        var id: UUID
        var title: String
        var emoji: String
        var year: Int
        var segments: [Segment]
        var time: Int?
        var span: Span?
        var endedOn: Date?
        var closed: Bool?
    }

    /// 表示時の目標内容の識別子。同じ日でも、内容を見直した古い通知は受け付けない。
    /// 回答の増減は含めない。保存するGoalの形式も変えない。
    var answerRevision: String? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let plan = AnswerPlan(id: id, title: title, emoji: emoji, year: year, segments: segments,
                              time: time, span: span, endedOn: endedOn, closed: closed)
        guard let data = try? encoder.encode(plan) else { return nil }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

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
    mutating func applyWidgetAnswer(_ key: String, shown: String, revision: String?, now: Date = .now) -> Bool {
        guard let revision, revision == answerRevision,
              answerDay(key, now: now) != nil, logState(key) == shown else { return false }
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
