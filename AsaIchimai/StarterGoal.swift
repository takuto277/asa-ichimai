import Foundation

/// 初めての決意を、今日できる小さな行動の言葉にする。保存形式は通常のGoalのまま。
struct StarterGoal: Identifiable {
    let id: String
    let title: String
    let emoji: String

    static let choices = [
        StarterGoal(id: "walk", title: "夕食後に5分散歩する", emoji: "🏃"),
        StarterGoal(id: "read", title: "歯みがき後に本を1ページ読む", emoji: "📖"),
        StarterGoal(id: "learn", title: "昼休みに1分英語を聞く", emoji: "🎧"),
    ]

    var pace: Pace { Pace(times: 3, period: .week) }
    var span: Span { .days30 }

    func makeGoal(now: Date = .now) -> Goal {
        let today = cal.startOfDay(for: now)
        return Goal(year: Goal.year(startingOn: today), title: title, emoji: emoji,
                    segments: [.init(start: today, pace: pace)], span: span)
    }
}

/// 保存成功時だけ、画面で明示したアプリ全体の通知設定を変更する。
enum RegistrationNotification {
    static func preference(saved: Bool, requested: Bool, allowed: Bool) -> Bool? {
        saved ? requested && allowed : nil
    }
}
