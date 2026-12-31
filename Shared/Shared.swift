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

    static func load<T: Decodable>(_ key: String) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    static func save(_ key: String, _ value: some Encodable) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
    }

    /// 前の版はアプリだけの場所に保存していた。1度だけ写し、元のデータは消さずに残す。
    static func migrate() {
        guard !defaults.bool(forKey: "migrated") else { return }
        for key in ["goals.v2", "goals.v1", "settings.v1", "entries.v1"] where defaults.object(forKey: key) == nil {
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

    init() {}
    init(goal: UUID, day: String) { self.goal = goal.uuidString; self.day = day }

    func perform() async throws -> some IntentResult {
        guard var goals: [Goal] = Shared.load("goals.v2"),
              let i = goals.firstIndex(where: { $0.id.uuidString == goal }) else { return .result() }
        goals[i].logs[day] = goals[i].logs[day]?.done == true ? nil : .init(done: true)
        Shared.save("goals.v2", goals)
        Reminder.reschedule(goals, Shared.load("settings.v1") ?? Shared.Basics())
        // 通知の予約が届いてから終わる
        _ = await UNUserNotificationCenter.current().pendingNotificationRequests()
        return .result()
    }
}
