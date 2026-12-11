import Foundation
import UserNotifications

/// 每日提醒：本地通知，不需要服务端
enum Notifier {

    static let id = "word.daily"

    static func request(_ done: ((Bool) -> Void)? = nil) {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge]) { ok, _ in
                DispatchQueue.main.async { done?(ok) }
            }
    }

    static func schedule(hour: Int, minute: Int, due: Int) {
        let c = UNUserNotificationCenter.current()
        c.removePendingNotificationRequests(withIdentifiers: [id])
        let content = UNMutableNotificationContent()
        content.title = "该背单词了"
        content.body = due > 0 ? "今天有 \(due) 个词等着复习" : "花几分钟学几个新词"
        content.sound = .default
        var comp = DateComponents()
        comp.hour = hour
        comp.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: comp, repeats: true)
        c.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    static func cancel() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [id])
    }
}
