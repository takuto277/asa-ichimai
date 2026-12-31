import UIKit
import UserNotifications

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
        await MainActor.run {
            #if DEBUG
            // 見本モードのままだと、本当の目標に答えられない
            AppStore.shared.sample = nil
            #endif
            AppStore.shared.answer(id, done: action == "DONE", key: day)
        }
    }
}
