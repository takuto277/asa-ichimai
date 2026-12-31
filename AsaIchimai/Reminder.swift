import UIKit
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
    @MainActor static func reschedule(_ store: AppStore) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        // アプリ内で答えた分の通知は、通知センターからも消す
        center.removeDeliveredNotifications(withIdentifiers: store.goals.flatMap { goal in
            goal.logs.keys.map { "\(goal.id)-\($0)" }
        })
        guard store.settings.notify, !store.active.isEmpty else { return }
        var left = 60
        for offset in 0..<28 {
            let day = cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: .now))!
            for goal in store.active where goal.asks(on: day) {
                let time = store.time(of: goal)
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

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Reminder.registerActions()
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let info = response.notification.request.content.userInfo
        let action = response.actionIdentifier
        guard ["DONE", "MISSED"].contains(action),
              let id = (info["goal"] as? String).flatMap(UUID.init(uuidString:)),
              let day = info["day"] as? String else { return }
        await MainActor.run { AppStore.shared.answer(id, done: action == "DONE", key: day) }
    }
}
