import Foundation
import UserNotifications

/// One fake message.
struct FakeMessage {
    var sender: String
    var text: String
    var group: String      // empty = private chat
    var delay: Int         // seconds
    var withSound: Bool
}

/// Fake messages are normal iPhone notifications that look like a chat message
/// (sender as the title, text as the body, grouped per chat).
/// iOS does not let apps put fake messages inside the real Messages app,
/// so these come from "Test Bench" instead.
final class MessageManager: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = MessageManager()

    static let messageCategory = "FAKE_MESSAGE"
    static let missedCallCategory = "FAKE_MISSED_CALL"

    @Published private(set) var permission: String = "Not asked yet"

    private let center = UNUserNotificationCenter.current()
    private var log: EventLog { EventLog.shared }

    override init() {
        super.init()
        center.delegate = self
        registerCategories()
        refreshPermission()
    }

    // MARK: - Permission

    func requestPermission() {
        center.requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] granted, error in
            if let error = error {
                self?.log.add("Messages: permission error — \(error.localizedDescription)")
            } else if !granted {
                self?.log.add("Messages: notifications are OFF — turn them on in Settings › Test Bench")
            }
            self?.refreshPermission()
        }
    }

    func refreshPermission() {
        center.getNotificationSettings { [weak self] settings in
            let text: String
            switch settings.authorizationStatus {
            case .authorized: text = "Allowed"
            case .denied: text = "Blocked — enable in Settings"
            case .provisional: text = "Quiet (provisional)"
            case .ephemeral: text = "Temporary"
            case .notDetermined: text = "Not asked yet"
            @unknown default: text = "Unknown"
            }
            DispatchQueue.main.async { self?.permission = text }
        }
    }

    // MARK: - Buttons the notification shows

    private func registerCategories() {
        let reply = UNTextInputNotificationAction(
            identifier: "REPLY",
            title: "Reply",
            options: [],
            textInputButtonTitle: "Send",
            textInputPlaceholder: "Message")
        let markRead = UNNotificationAction(identifier: "MARK_READ", title: "Mark as Read", options: [])
        let message = UNNotificationCategory(
            identifier: Self.messageCategory,
            actions: [reply, markRead],
            intentIdentifiers: [],
            options: [.customDismissAction])

        let callBack = UNNotificationAction(identifier: "CALL_BACK", title: "Call Back", options: [])
        let missed = UNNotificationCategory(
            identifier: Self.missedCallCategory,
            actions: [callBack],
            intentIdentifiers: [],
            options: [.customDismissAction])

        center.setNotificationCategories([message, missed])
    }

    // MARK: - Sending

    func send(_ message: FakeMessage) {
        let content = UNMutableNotificationContent()
        content.title = message.sender
        if !message.group.isEmpty { content.subtitle = message.group }
        content.body = message.text
        content.sound = message.withSound ? .default : nil
        content.threadIdentifier = "chat-" + (message.group.isEmpty ? message.sender : message.group)
        content.categoryIdentifier = Self.messageCategory
        content.userInfo = ["sender": message.sender]
        schedule(content, delay: message.delay, what: "message from \(message.sender)")
    }

    /// Several messages in a row, `gap` seconds apart.
    func sendBurst(_ message: FakeMessage, count: Int, gap: Int) {
        for i in 0..<count {
            var m = message
            m.text = "\(message.text) (\(i + 1)/\(count))"
            m.delay = message.delay + i * gap
            send(m)
        }
    }

    func postMissedCall(from name: String, number: String) {
        let content = UNMutableNotificationContent()
        content.title = "Missed call"
        content.body = number.isEmpty ? name : "\(name) · \(number)"
        content.sound = .default
        content.threadIdentifier = "missed-calls"
        content.categoryIdentifier = Self.missedCallCategory
        schedule(content, delay: 0, what: "missed-call notice for \(name)")
    }

    func clearAll() {
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
        log.add("Messages: cleared all waiting and shown notifications")
    }

    private func schedule(_ content: UNMutableNotificationContent, delay: Int, what: String) {
        let trigger: UNNotificationTrigger? = delay > 0
            ? UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(delay), repeats: false)
            : nil
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger)
        center.add(request) { [weak self] error in
            if let error = error {
                self?.log.add("Messages: could not schedule \(what) — \(error.localizedDescription)")
            } else {
                self?.log.add(delay > 0 ? "Messages: \(what) in \(delay) s" : "Messages: \(what) sent")
            }
        }
    }

    // MARK: - What happened to the notification

    /// Show the banner even when the app is open, so it still reaches the watch.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let title = response.notification.request.content.title
        switch response.actionIdentifier {
        case UNNotificationDefaultActionIdentifier:
            log.add("Messages: '\(title)' was opened")
        case UNNotificationDismissActionIdentifier:
            log.add("Messages: '\(title)' was DISMISSED (cleared on phone or watch)")
        case "REPLY":
            let text = (response as? UNTextInputNotificationResponse)?.userText ?? ""
            log.add("Messages: REPLY to '\(title)': \(text)")
        case "MARK_READ":
            log.add("Messages: '\(title)' marked as read")
        case "CALL_BACK":
            log.add("Messages: 'Call Back' pressed on the missed call")
        default:
            log.add("Messages: action \(response.actionIdentifier) on '\(title)'")
        }
        completionHandler()
    }
}
