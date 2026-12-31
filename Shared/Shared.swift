import AppIntents
import Foundation
import UserNotifications

/// アプリとウィジェットの両方から読み書きする保存場所。
enum Shared {
    static let defaults = UserDefaults(suiteName: "group.io.github.takuto277.asaichimai")!

    /// 設定のうち、ウィジェットと通知で使うものだけ。
    struct Basics: Decodable {
        var notify = false
        var hour = 21
        var minute = 0
        var theme: Theme?
        var buddy: Buddy?
    }

    private static func data(_ key: String) throws -> Data? {
        guard defaults.object(forKey: key) != nil else { return nil }
        guard let bytes = defaults.data(forKey: key) else { throw GoalStorage.Failure.invalidValue }
        return bytes
    }

    static func read<T: Decodable>(_ key: String) throws -> T? {
        let bytes: Data?
        if key == "settings.v1" {
            bytes = try storage().loadSettings(legacy: { try data(key) },
                                               validate: { _ = try JSONDecoder().decode(T.self, from: $0) })
        } else { bytes = try data(key) }
        guard let bytes else { return nil }
        return try JSONDecoder().decode(T.self, from: bytes)
    }

    static func load<T: Decodable>(_ key: String) -> T? { try? read(key) }

    static func saveSettings<T: Codable>(_ value: T) throws {
        let bytes = try JSONEncoder().encode(value)
        try storage().saveSettings(bytes, legacy: { try data("settings.v1") },
                                   validate: { _ = try JSONDecoder().decode(T.self, from: $0) },
                                   mirror: { defaults.set($0, forKey: "settings.v1") })
    }

    static func reconcileNotifications(_ apply: ([Goal], Basics) async throws -> Void) async throws {
        try await storage().reconcile(legacyGoals: { try data("goals.v2") },
                                      legacySettings: { try data("settings.v1") },
                                      validateSettings: { _ = try JSONDecoder().decode(Basics.self, from: $0) }) { state in
            // 初期設定にするのはキーが無いときだけ。読めない場合は通知を変更しない。
            let basics = try state.settingsBytes.map { try JSONDecoder().decode(Basics.self, from: $0) } ?? Basics()
            try await apply(state.goals, basics)
        }
    }

    private static func storage() throws -> GoalStorage {
        guard let directory = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.io.github.takuto277.asaichimai") else {
            throw GoalStorage.Failure.unavailable
        }
        return GoalStorage(directory: directory.appendingPathComponent("goal-storage", isDirectory: true))
    }

    static func readGoals() throws -> [Goal]? {
        try storage().load(legacy: { try data("goals.v2") })
    }

    static func updateGoals(_ change: (inout [Goal]) -> Bool) throws -> [Goal] {
        try storage().mutate(legacy: { try data("goals.v2") }, mirror: { defaults.set($0, forKey: "goals.v2") }, change)
    }

    /// 前の版はアプリだけの場所に保存していた。1度だけ写し、元のデータは消さずに残す。
    static func migrate() {
        guard !defaults.bool(forKey: "migrated") else { return }
        for key in ["goals.v2", "goals.v1", "settings.v1"] where defaults.object(forKey: key) == nil {
            if let data = UserDefaults.standard.data(forKey: key) { defaults.set(data, forKey: key) }
        }
        defaults.set(true, forKey: "migrated")
    }
}

/// ウィジェットの「できた」。もう一度押すと取り消す。
struct AnswerIntent: AppIntent {
    static let title: LocalizedStringResource = "できた"
    static let isDiscoverable = false

    @Parameter(title: "目標") var goal: String
    @Parameter(title: "日付") var day: String
    /// 表示されたときの回答と、実際の回答が違えば何も書き換えない。
    @Parameter(title: "表示時の状態") var shown: String?
    @Parameter(title: "表示時の目標") var revision: String?

    init() {}
    init(goal: UUID, day: String, shown: String, revision: String?) {
        self.goal = goal.uuidString; self.day = day; self.shown = shown; self.revision = revision
    }

    func perform() async throws -> some IntentResult {
        guard let shown, let revision else { return .result() }
        var changed = false
        _ = try Shared.updateGoals { goals in
            guard let i = goals.firstIndex(where: { $0.id.uuidString == goal }),
                  goals[i].applyWidgetAnswer(day, shown: shown, revision: revision) else { return false }
            changed = true
            return true
        }
        if changed {
            // 最新の共有記録を読み直し、予約の再調整が済んでから終わる。
            await Reminder.reschedule()
        }
        return .result()
    }
}
