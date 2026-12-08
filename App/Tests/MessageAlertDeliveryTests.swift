@testable import DistrictAI
import UserNotifications
import XCTest

/// The notification service extension's delivery, moved into the shared code so it can be
/// tested here (#155): the payload it reads, the title it writes, and the content handler
/// called exactly once.
final class MessageAlertDeliveryTests: XCTestCase {
    private static let template = "New message · {name}"

    private static func alert() -> UNNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "New message"
        content.body = "Is Thursday still good?"
        return content
    }

    /// Delivered alerts, recorded by the handler.
    private final class Delivered: @unchecked Sendable {
        private let lock = NSLock()
        private var contents: [UNNotificationContent] = []

        var all: [UNNotificationContent] {
            lock.withLock { contents }
        }

        func record(_ content: UNNotificationContent) {
            lock.withLock { contents.append(content) }
        }
    }

    func testANameIsPutInTheTitleAndNothingElseChanges() {
        let delivered = Delivered()
        let delivery = MessageAlertDelivery(original: Self.alert(), handler: delivered.record)
        delivery.finish(named: "Avery", template: Self.template)
        XCTAssertEqual(delivered.all.map(\.title), ["New message · Avery"])
        XCTAssertEqual(delivered.all.first?.body, "Is Thursday still good?")
    }

    /// ⛔ NO NAME, OR A TEMPLATE THAT DID NOT LOAD, IS THE ALERT AS SENT.
    func testNoNameOrNoTemplateIsTheAlertAsSent() {
        let original = Self.alert()
        XCTAssertTrue(MessageAlertDelivery.content(from: original, name: nil, template: Self.template) === original)
        let untranslated = MessageAlertNaming.titleKey
        XCTAssertTrue(MessageAlertDelivery.content(from: original, name: "Avery", template: untranslated) === original)
    }

    /// ⛔ EXACTLY ONCE: the answer and the expiry both finish, and only the first is delivered.
    func testTheHandlerIsCalledOnceWhicheverFinishesFirst() {
        let delivered = Delivered()
        let delivery = MessageAlertDelivery(original: Self.alert(), handler: delivered.record)
        delivery.finish(named: nil, template: Self.template)
        delivery.finish(named: "Avery", template: Self.template)
        XCTAssertEqual(delivered.all.map(\.title), ["New message"])
    }

    /// ⛔ EXACTLY ONCE UNDER A RACE: many finishes at once still deliver one alert.
    func testConcurrentFinishesDeliverOnce() {
        let delivered = Delivered()
        let delivery = MessageAlertDelivery(original: Self.alert(), handler: delivered.record)
        DispatchQueue.concurrentPerform(iterations: 64) { index in
            delivery.finish(named: index.isMultiple(of: 2) ? "Avery" : nil, template: Self.template)
        }
        XCTAssertEqual(delivered.all.count, 1)
    }

    /// The payload is the string values by their string keys; anything else is left out.
    func testThePayloadKeepsOnlyStringPairs() {
        let payload = MessageAlertDelivery.payload([
            "threadKey": "contact:contact_1",
            "workspaceId": "ws_1",
            "badge": 3,
            7: "numbered key",
        ])
        XCTAssertEqual(payload, ["threadKey": "contact:contact_1", "workspaceId": "ws_1"])
    }
}
