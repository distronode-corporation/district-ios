import Foundation
import UserNotifications

/// The notification service extension's delivery of one alert: the payload it reads, the title
/// it writes, and the content handler called exactly once (#155).
///
/// ⚠️ SHARED BY THE APP AND THE EXTENSION (`project.yml` compiles `App/NotifyShared` into both),
/// so the app's tests can reach it: an app-hosted unit test cannot load an extension's own
/// code. ``NotificationService`` keeps only the system callbacks.
///
/// ⛔ THE CONTENT HANDLER IS CALLED EXACTLY ONCE, whichever comes first: the answer, or
/// `serviceExtensionTimeWillExpire`. A second call is ignored, a missing one would leave iOS
/// to show the original late.
///
/// ⚠️ `@unchecked Sendable`: the handler and the original content are set once, in `init`,
/// before any task starts, and the handler is taken under ``lock``.
final class MessageAlertDelivery: @unchecked Sendable {
    private let lock = NSLock()
    private var deliver: ((UNNotificationContent) -> Void)?
    private let original: UNNotificationContent

    init(original: UNNotificationContent, handler: @escaping (UNNotificationContent) -> Void) {
        self.original = original
        deliver = handler
    }

    /// Deliver the alert: with `name` in its title when there is one and `template` words it,
    /// as sent otherwise. Only the first call delivers.
    func finish(named name: String?, template: String) {
        let handler = lock.withLock { () -> ((UNNotificationContent) -> Void)? in
            defer { deliver = nil }
            return deliver
        }
        handler?(Self.content(from: original, name: name, template: template))
    }

    /// The payload's string values by their string keys; anything else is left out.
    static func payload(_ userInfo: [AnyHashable: Any]) -> [String: String] {
        userInfo.reduce(into: [String: String]()) { flat, pair in
            if let key = pair.key as? String, let value = pair.value as? String {
                flat[key] = value
            }
        }
    }

    /// The alert with the sender's name in its title, or the alert exactly as sent.
    static func content(
        from original: UNNotificationContent,
        name: String?,
        template: String
    ) -> UNNotificationContent {
        guard let name,
              let title = MessageAlertNaming.title(template: template, name: name),
              let named = original.mutableCopy() as? UNMutableNotificationContent
        else { return original }
        named.title = title
        return named
    }
}
