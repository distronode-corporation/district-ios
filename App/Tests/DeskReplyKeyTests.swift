@testable import DistrictAI
import DistrictData
import DistrictModel
import DistrictNetwork
import Foundation
import XCTest

/// The idempotency key of a Desk reply: the same words sent again after a failure carry the
/// same key, so a customer does not get one reply twice.
@MainActor
final class DeskReplyKeyTests: XCTestCase {
    /// ⛔ THE OTHER TEXT MAY HAVE BEEN POSTED TOO. One reply going through says nothing about it.
    func testASuccessKeepsTheKeyOfAnotherFailedText() async throws {
        let transport = SettingsTransport(responses: [
            (500, "{}"),
            (500, "{}"),
            (200, Self.replayed),
            (500, "{}"),
            (500, "{}"),
        ])
        let model = Self.model(transport)

        for text in ["On it.", "On it today.", "On it.", "On it today."] {
            model.editDraft(text)
            await model.sendReply()
        }

        let keys = try DeskRequestKeys.sent(transport)
        XCTAssertEqual(keys.count, 4)
        XCTAssertEqual(keys[1], keys[3])
        XCTAssertEqual(Set(keys).count, 2)
    }

    func testTheSameWordsKeepTheirKeyAfterALostAnswer() async throws {
        let transport = SettingsTransport(responses: [(500, "{}"), (200, Self.replayed), (500, "{}")])
        let model = Self.model(transport)

        model.editDraft("On it.")
        await model.sendReply()
        XCTAssertEqual(model.draft, "On it.")
        // An edit that is undone is still the same reply.
        model.editDraft("On it. ")
        await model.sendReply()

        XCTAssertEqual(model.draft, "")
        XCTAssertEqual(model.notice, DeskCopy.replySentNotShown)
        let keys = try DeskRequestKeys.sent(transport)
        XCTAssertEqual(keys.count, 2)
        XCTAssertEqual(Set(keys).count, 1)
    }

    func testChangedWordsGetANewKey() async throws {
        let transport = SettingsTransport(responses: [(500, "{}"), (500, "{}")])
        let model = Self.model(transport)

        model.editDraft("On it.")
        await model.sendReply()
        model.editDraft("On it today.")
        await model.sendReply()

        let keys = try DeskRequestKeys.sent(transport)
        XCTAssertEqual(keys.count, 2)
        XCTAssertEqual(Set(keys).count, 2)
    }

    func testGoingBackToTheFirstWordsKeepsTheirKey() async throws {
        let transport = SettingsTransport(responses: [(500, "{}"), (500, "{}"), (500, "{}")])
        let model = Self.model(transport)

        for words in ["On it.", "On it today.", "On it."] {
            model.editDraft(words)
            await model.sendReply()
        }

        let keys = try DeskRequestKeys.sent(transport)
        XCTAssertEqual(keys.count, 3)
        XCTAssertEqual(keys.first, keys.last)
        XCTAssertNotEqual(keys[0], keys[1])
        XCTAssertEqual(keys, keys.map { $0.lowercased() })
    }

    /// ⚠️ "OK" TWICE IS TWO REPLIES. A key kept past a success would drop the second.
    func testTheSameWordsAfterASuccessAreANewReply() async throws {
        let transport = SettingsTransport(responses: [
            (200, Self.replayed),
            (500, "{}"),
            (200, Self.replayed),
            (500, "{}"),
        ])
        let model = Self.model(transport)

        model.editDraft("OK")
        await model.sendReply()
        model.editDraft("OK")
        await model.sendReply()

        let keys = try DeskRequestKeys.sent(transport)
        XCTAssertEqual(keys.count, 2)
        XCTAssertEqual(Set(keys).count, 2)
    }

    /// ⛔ A REPLAYED ANSWER IS THE FIRST WRITE'S. The ticket here was resolved after that write,
    /// so taking the answer's status would show it as waiting again.
    func testAReplayedAnswerDoesNotBringBackAnOldStatus() async {
        let transport = SettingsTransport(responses: [
            (200, Self.thread(status: "open")),
            (200, Self.replayedReply(status: "waiting")),
            (200, Self.thread(status: "resolved")),
        ])
        let model = Self.model(transport)
        await model.load()

        model.editDraft("On it.")
        await model.sendReply()

        XCTAssertEqual(model.ticket?.status, "resolved")
        XCTAssertEqual(model.draft, "")
        XCTAssertNil(model.notice)
    }

    /// ⚠️ THE REPLY IS POSTED WHATEVER THE NEXT READ SAYS. A failure screen instead of the thread
    /// would hide that, and the reply would be typed again under a new key.
    func testAReplayedAnswerIsConfirmedWhenTheThreadCannotBeRead() async {
        let transport = SettingsTransport(responses: [
            (200, Self.thread(status: "open")),
            (200, Self.replayedReply(status: "waiting")),
            (500, "{}"),
        ])
        let model = Self.model(transport)
        await model.load()

        model.editDraft("On it.")
        await model.sendReply()

        XCTAssertEqual(model.ticket?.status, "open", "the thread stays on screen")
        XCTAssertEqual(model.draft, "")
        XCTAssertEqual(model.notice, DeskCopy.replySentNotShown)
    }

    // MARK: - Helpers

    private static func model(_ transport: SettingsTransport) -> DeskTicketModel {
        DeskTicketModel(
            desk: DeskRepository(client: ApiClient(
                baseURL: ApiClient.productionBaseURL,
                transport: transport,
                accessToken: { "session-token" }
            )),
            workspaceId: "ws_1",
            ticketId: "tkt_1",
            role: .client
        )
    }

    /// The service's answer to a key it has seen, when it has no reply to show.
    private static let replayed = #"{"success":true,"deduplicated":true}"#

    private static let message = #"""
    {"id":"msg_1","authorType":"team","body":"On it.","createdAt":"2026-09-06T09:45:00.000Z"}
    """#

    private static func replayedReply(status: String) -> String {
        #"""
        {"success":true,"deduplicated":true,"notified":true,"ticket":\#(ticket(status: status)),
         "message":\#(message)}
        """#
    }

    private static func thread(status: String) -> String {
        #"{"success":true,"ticket":\#(ticket(status: status, messages: #","messages":[]"#))}"#
    }

    private static func ticket(status: String, messages: String = "") -> String {
        #"""
        {"id":"tkt_1","reference":7,"displayReference":"T-7","subject":"Refund not received",
         "status":"\#(status)","source":"manual","contactId":null,"requesterName":null,
         "requesterEmail":null,"requesterPhone":null,"createdAt":"2026-09-06T09:41:00.000Z",
         "updatedAt":"2026-09-06T09:45:00.000Z","resolvedAt":null,"messageCount":1\#(messages)}
        """#
    }
}

/// The idempotency keys of the writes a transport was sent, in order.
enum DeskRequestKeys {
    static func sent(_ transport: SettingsTransport) throws -> [String] {
        try transport.requests.filter { $0.method == .post }.map { request in
            let body = try XCTUnwrap(request.body)
            let object = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
            return try XCTUnwrap(object["idempotencyKey"] as? String)
        }
    }
}
