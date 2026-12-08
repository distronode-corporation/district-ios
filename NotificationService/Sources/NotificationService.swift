import Foundation
import UserNotifications

/// Puts the sender's name on a message alert, and leaves every other alert exactly as sent.
///
/// ⛔ THE EXTENSION HOLDS NO SESSION AND REFRESHES NOTHING. It reads one item, the notify-read
/// token in the shared Keychain group (the only group it is entitled to), and asks one route
/// one question. See ``MessageAlertNaming`` for the decisions and why each failure is the
/// alert as sent.
///
/// The bookkeeping (the payload, the title, the handler called exactly once) is
/// ``MessageAlertDelivery``, in the shared code the app's tests reach.
final class NotificationService: UNNotificationServiceExtension, @unchecked Sendable {
    private var delivery: MessageAlertDelivery?
    private var work: Task<Void, Never>?

    override func didReceive(
        _ request: UNNotificationRequest,
        withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void
    ) {
        let content = request.content
        delivery = MessageAlertDelivery(original: content, handler: contentHandler)
        let payload = MessageAlertDelivery.payload(content.userInfo)
        guard let target = MessageAlertNaming.target(
            categoryIdentifier: content.categoryIdentifier,
            payload: payload
        ) else {
            finish(named: nil)
            return
        }
        let tokens = NotifyTokenKeychain()
        work = Task { [weak self] in
            let name = await MessageAlertNaming.senderName(
                of: target,
                tokens: tokens,
                fetcher: Self.fetcher(tokens: tokens),
                now: Date()
            )
            self?.finish(named: name)
        }
    }

    /// ⚠️ EPHEMERAL, AND GIVEN UP AT THE BUDGET: nothing is cached to disk, and a request still
    /// open at five seconds is cancelled rather than left running behind a delivered alert.
    private static func fetcher(tokens: NotifyTokenKeychain) -> NotifyReadSenderNameFetcher {
        let budget = MessageAlertNaming.budget.components
        let transport = URLSessionHTTPTransport(
            configuration: .ephemeral,
            requestTimeout: TimeInterval(budget.seconds) + TimeInterval(budget.attoseconds) / 1e18
        )
        return NotifyReadSenderNameFetcher(transport: transport) { tokens.clear(ifStill: $0) }
    }

    override func serviceExtensionTimeWillExpire() {
        work?.cancel()
        finish(named: nil)
    }

    /// Deliver the alert once, in the language the extension's bundle words its title in.
    private func finish(named name: String?) {
        let template = Bundle.main.localizedString(forKey: MessageAlertNaming.titleKey, value: nil, table: nil)
        delivery?.finish(named: name, template: template)
    }
}
