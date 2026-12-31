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

    /// 最新の記録と設定で、通知の差分だけを反映する。アプリ/ウィジェットから同時に
    /// 呼ばれても直列化し、再調整中に記録が変わった場合はその内容でやり直す。
    static func reschedule() async {
        do {
            try await Shared.reconcileNotifications { goals, settings in
                try await apply(goals, settings)
            }
        } catch {
            // 共有データが読めないときに、通知を初期設定で消さない。
            // 次に正常に起動・回答・設定変更したとき再調整する。
        }
    }

    private static func apply(_ goals: [Goal], _ settings: Shared.Basics) async throws {
        let center = UNUserNotificationCenter.current()
        let desired = requests(goals, settings)
        let existing = await center.pendingNotificationRequests()
        let old = existing.filter { $0.content.categoryIdentifier == category }
        let ids = Set(desired.map(\.identifier))
        let obsolete = old.filter { !ids.contains($0.identifier) }.map(\.identifier)
        if !obsolete.isEmpty { center.removePendingNotificationRequests(withIdentifiers: obsolete) }

        // 古い目標の文言・日時を含む通知も、同じIDで安全に置き換える。
        let byID = Dictionary(uniqueKeysWithValues: old.map { ($0.identifier, $0) })
        for request in desired {
            if let previous = byID[request.identifier],
               previous.content.title == request.content.title,
               previous.content.body == request.content.body,
               (previous.content.userInfo["revision"] as? String) == (request.content.userInfo["revision"] as? String),
               (previous.trigger as? UNCalendarNotificationTrigger)?.dateComponents == (request.trigger as? UNCalendarNotificationTrigger)?.dateComponents {
                continue
            }
            try await center.add(request)
        }
        // すでに回答した日、見直し前、期限切れの配信済み通知は通知センターから外す。
        let delivered = await center.deliveredNotifications()
        let byGoal = Dictionary(uniqueKeysWithValues: goals.map { ($0.id.uuidString, $0) })
        let expired = delivered.filter { item in
            let request = item.request
            guard request.content.categoryIdentifier == category else { return false }
            let info = request.content.userInfo
            guard settings.notify, let id = info["goal"] as? String, let goal = byGoal[id],
                  let day = info["day"] as? String,
                  let revision = info["revision"] as? String,
                  goal.answerRevision == revision, goal.canAnswer(day) else { return true }
            return false
        }.map { $0.request.identifier }
        if !expired.isEmpty { center.removeDeliveredNotifications(withIdentifiers: expired) }
        _ = await center.pendingNotificationRequests()
    }

    /// iOSが予約できるのは64件まで。近い日から順に、60件か4週間分まで入れる。
    private static func requests(_ goals: [Goal], _ settings: Shared.Basics) -> [UNNotificationRequest] {
        let active = goals.filter { $0.endedOn == nil && $0.end > .now }
        guard settings.notify, !active.isEmpty else { return [] }
        var requests: [UNNotificationRequest] = []
        for offset in 0..<28 {
            let day = cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: .now))!
            for goal in active where goal.asks(on: day) {
                let time = goal.time ?? settings.hour * 60 + settings.minute
                var when = cal.dateComponents([.year, .month, .day], from: day)
                when.hour = time / 60
                when.minute = time % 60
                guard let fire = cal.date(from: when), fire > .now, let revision = goal.answerRevision else { continue }
                guard requests.count < 60 else { return requests }
                let content = UNMutableNotificationContent()
                content.title = "\(goal.emoji) \(goal.title)、やった？"
                content.body = "長押しで答えられます。できなかった日も、記録になります。"
                content.sound = .default
                content.categoryIdentifier = category
                content.userInfo = ["goal": goal.id.uuidString, "day": dayKey(day), "revision": revision]
                requests.append(UNNotificationRequest(
                    identifier: "\(goal.id)-\(dayKey(day))", content: content,
                    trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: false)))
            }
        }
        return requests
    }
}
