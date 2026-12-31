import Foundation
import UserNotifications

/// 「やった？」の通知。長押しすると、アプリを開かずに答えられる。
enum Reminder {
    static let category = "CHECK"

    static func registerActions() {
        let done = UNNotificationAction(identifier: "DONE", title: "できた 🌸")
        let missed = UNNotificationAction(identifier: "MISSED", title: "できなかった")
        UNUserNotificationCenter.current().setNotificationCategories([
            UNNotificationCategory(identifier: category, actions: [done, missed], intentIdentifiers: []),
        ])
    }

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// iOSが予約できるのは64件まで。近い日から順に、60件か4週間分まで入れる。
    static func reschedule(_ goals: [Goal], _ settings: Shared.Basics) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        // アプリ内で答えた分の通知は、通知センターからも消す
        center.removeDeliveredNotifications(withIdentifiers: goals.flatMap { goal in
            goal.logs.keys.map { "\(goal.id)-\($0)" }
        })
        let active = goals.filter { $0.endedOn == nil && $0.end > .now }
        guard settings.notify, !active.isEmpty else { return }
        var left = 60
        for offset in 0..<28 {
            let day = cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: .now))!
            for goal in active where goal.asks(on: day) {
                let time = goal.time ?? settings.hour * 60 + settings.minute
                var when = cal.dateComponents([.year, .month, .day], from: day)
                when.hour = time / 60
                when.minute = time % 60
                guard let fire = cal.date(from: when), fire > .now else { continue }
                guard left > 0 else { return }
                left -= 1
                let content = UNMutableNotificationContent()
                content.title = "\(goal.emoji) \(goal.title)、やった？"
                content.body = "長押しで答えられます。できなかった日も、記録になります。"
                content.sound = .default
                content.categoryIdentifier = category
                content.userInfo = ["goal": goal.id.uuidString, "day": dayKey(day)]
                center.add(UNNotificationRequest(
                    identifier: "\(goal.id)-\(dayKey(day))", content: content,
                    trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: false)))
            }
        }
    }
}
