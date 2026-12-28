@testable import DistrictAI
import DistrictData
import DistrictModel
import DistrictNetwork
import Foundation
import XCTest

/// Raising a Desk ticket on a customer's behalf.
///
/// ⛔ ONE TICKET PER SUBMIT, WHATEVER THE TAPS. The service's check on the
/// idempotency key is fail-open, so a second call that reaches the wire can be a second
/// ticket in a human's queue. A disabled button does not stop two taps
/// dispatched before a re-render; ``DeskModel/createTicket(_:)`` has to.
@MainActor
final class DeskModelCreateTests: XCTestCase {
    /// ⚠️ THE FIRST POST IS HELD OPEN UNTIL THE SECOND CALL HAS RETURNED. A transport that
    /// answers at once lets the first create finish, and clear the flag, before the second
    /// one starts; two sequential creates then rightly send two requests, and the test
    /// failed on scheduling alone (#198).
    func testTwoConcurrentCreatesSendOneRequest() async {
        let transport = ParityTransport()
        transport.on(.post, "/tickets", 200, Self.created)
        transport.on(.get, "/tickets", 200, Self.queue)
        let gate = transport.hold(.post, "/tickets")
        let model = Self.model(transport)

        let first = Task { await model.createTicket(Self.draft) }
        await waitUntil { Self.posts(transport) == 1 }
        let second = await model.createTicket(Self.draft)
        XCTAssertTrue(model.creating, "the first create is still in flight")
        gate.open()
        let outcomes = await [first.value, second]

        XCTAssertEqual(Self.posts(transport), 1, "the second create must not reach the wire")
        XCTAssertEqual(outcomes.filter(\.self).count, 1, "exactly one create succeeds")
        XCTAssertFalse(model.creating, "the flag clears when the create finishes")
    }

    /// ⚠️ THE FLAG IS A LOCK FOR ONE ROUND TRIP, NOT A LATCH. A later ticket is a new
    /// submit and goes out.
    func testASecondCreateAfterTheFirstFinishesIsSent() async {
        let transport = SettingsTransport([Self.created, Self.queue, Self.created, Self.queue])
        let model = Self.model(transport)

        let first = await model.createTicket(Self.draft)
        let second = await model.createTicket(Self.draft)

        XCTAssertTrue(first)
        XCTAssertTrue(second)
        XCTAssertEqual(transport.requests.filter { $0.method == .post }.count, 2)
    }

    /// ⛔ A CREATE WHOSE ANSWER WAS LOST IS SENT AGAIN UNDER THE SAME KEY, which is how the
    /// service knows it already has the ticket.
    func testTheSameDraftKeepsItsKeyAcrossFailures() async throws {
        let transport = SettingsTransport(responses: [
            (500, "{}"),
            (500, "{}"),
            (200, #"{"success":true,"deduplicated":true}"#),
            (200, Self.queue),
        ])
        let model = Self.model(transport)

        let first = await model.createTicket(Self.draft)
        let second = await model.createTicket(Self.draft)
        let third = await model.createTicket(Self.draft)

        XCTAssertEqual([first, second, third], [false, false, true])
        XCTAssertEqual(model.notice, DeskCopy.createDeduplicated)
        let keys = try DeskRequestKeys.sent(transport)
        XCTAssertEqual(keys.count, 3)
        XCTAssertEqual(Set(keys).count, 1, "every attempt carries the first one's key")
    }

    func testAChangedDraftAndADraftAfterASuccessGetNewKeys() async throws {
        let transport = SettingsTransport(responses: [
            (500, "{}"),
            (200, Self.created),
            (200, Self.queue),
            (200, Self.created),
            (200, Self.queue),
        ])
        let model = Self.model(transport)
        var changed = Self.draft
        changed.requesterName = "Ada"

        _ = await model.createTicket(Self.draft)
        _ = await model.createTicket(changed)
        _ = await model.createTicket(changed)

        let keys = try DeskRequestKeys.sent(transport)
        XCTAssertEqual(keys.count, 3)
        XCTAssertEqual(Set(keys).count, 3)
    }

    func testBlanksAroundAFieldKeepTheKey() async throws {
        let transport = SettingsTransport(responses: [(500, "{}"), (500, "{}")])
        let model = Self.model(transport)
        var spaced = Self.draft
        spaced.requesterEmail = "ada@example.com "
        var clean = Self.draft
        clean.requesterEmail = "ada@example.com"

        _ = await model.createTicket(spaced)
        _ = await model.createTicket(clean)

        let keys = try DeskRequestKeys.sent(transport)
        XCTAssertEqual(keys.count, 2)
        XCTAssertEqual(Set(keys).count, 1, "both send the same ticket")
    }

    /// ⛔ A FORM CLOSED WHILE ITS TICKET IS ON THE WAY IS NOT OVER. The ticket may be opened and
    /// its answer lost, and the same words sent from the next form are then its retry.
    func testAFormClosedDuringItsSubmitKeepsTheKey() async {
        let transport = ParityTransport()
        transport.on(.post, "/tickets", 500, "{}")
        transport.on(.post, "/tickets", 500, "{}")
        let gate = transport.hold(.post, "/tickets")
        let model = Self.model(transport)

        let first = Task { await model.createTicket(Self.draft) }
        await waitUntil { Self.posts(transport) == 1 }
        model.ticketFormClosed()
        gate.open()
        _ = await first.value
        _ = await model.createTicket(Self.draft)

        let keys = transport.requests(to: "/tickets").compactMap { $0.json["idempotencyKey"] as? String }
        XCTAssertEqual(keys.count, 2)
        XCTAssertEqual(Set(keys).count, 1)
    }

    /// ⛔ ONLY THE TICKET ON ITS WAY KEEPS ITS KEY. An older draft that failed was given up with
    /// the form, and its words in the next one are a new ticket.
    func testAFormClosedDuringASubmitDropsTheKeysOfItsOtherDrafts() async {
        let transport = ParityTransport()
        transport.on(.post, "/tickets", 500, "{}")
        transport.on(.post, "/tickets", 500, "{}")
        transport.on(.post, "/tickets", 500, "{}")
        let model = Self.model(transport)
        var changed = Self.draft
        changed.requesterName = "Ada"

        _ = await model.createTicket(Self.draft)
        let gate = transport.hold(.post, "/tickets")
        let second = Task { await model.createTicket(changed) }
        await waitUntil { Self.posts(transport) == 2 }
        model.ticketFormClosed()
        gate.open()
        _ = await second.value
        _ = await model.createTicket(Self.draft)

        let keys = transport.requests(to: "/tickets").compactMap { $0.json["idempotencyKey"] as? String }
        XCTAssertEqual(keys.count, 3)
        XCTAssertEqual(Set(keys).count, 3)
    }

    /// ⚠️ A FORM THAT WAS CLOSED IS OVER. The same words typed into the next one are a new
    /// ticket, and an old key would make the service drop it.
    func testAReopenedFormGetsANewKey() async throws {
        let transport = SettingsTransport(responses: [(500, "{}"), (500, "{}")])
        let model = Self.model(transport)

        _ = await model.createTicket(Self.draft)
        model.ticketFormClosed()
        _ = await model.createTicket(Self.draft)

        let keys = try DeskRequestKeys.sent(transport)
        XCTAssertEqual(keys.count, 2)
        XCTAssertEqual(Set(keys).count, 2)
    }

    // MARK: - Helpers

    private static func model(_ transport: some HTTPTransport) -> DeskModel {
        DeskModel(
            desk: DeskRepository(client: ApiClient(
                baseURL: ApiClient.productionBaseURL,
                transport: transport,
                accessToken: { "session-token" }
            )),
            workspaceId: "ws_1",
            role: .client
        )
    }

    private static func posts(_ transport: ParityTransport) -> Int {
        transport.requests(to: "/tickets").filter { $0.method == .post }.count
    }

    private static var draft: DeskComposerState {
        var draft = DeskComposerState()
        draft.subject = "Refund not received"
        draft.message = "Ordered on the 3rd."
        return draft
    }

    private static let summary = #"""
    {"id":"tkt_1","reference":7,"displayReference":"T-7","subject":"Refund not received",
     "status":"open","source":"manual","contactId":null,"requesterName":null,
     "requesterEmail":null,"requesterPhone":null,"createdAt":"2026-09-06T09:41:00.000Z",
     "updatedAt":"2026-09-06T09:45:00.000Z","resolvedAt":null,"messageCount":1}
    """#

    private static let created = #"{"success":true,"ticket":\#(summary)}"#

    private static let queue = #"{"success":true,"tickets":[\#(summary)]}"#
}
