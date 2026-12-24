@testable import DistrictAI
import DistrictData
import DistrictNetwork
import Foundation
import XCTest

/// The reschedule sheet's slot reads when an older one answers last: the sheet starts one for
/// each day picked, and the times on screen have to be the picked day's.
@MainActor
final class SchedulingRescheduleSlotsOrderTests: XCTestCase {
    func testAnOlderDaysTimesNeverReplaceThePickedDays() async throws {
        let transport = ParityTransport()
        transport.on(.post, Self.route, 200, Self.slots("2026-09-21T09:00:00Z"))
        transport.on(.post, Self.route, 200, Self.slots("2026-09-22T09:00:00Z"))
        let model = try await Self.pickTwoDays(transport)

        XCTAssertEqual(Self.starts(model), ["2026-09-22T09:00:00Z"])
        XCTAssertEqual(model.selectedStart, "2026-09-22T09:00:00Z", "the time chosen meanwhile stays chosen")
    }

    func testAnOlderDaysFailureNeverReplacesThePickedDaysTimes() async throws {
        let transport = ParityTransport()
        transport.on(.post, Self.route, 500, "{}")
        transport.on(.post, Self.route, 200, Self.slots("2026-09-22T09:00:00Z"))
        let model = try await Self.pickTwoDays(transport)

        XCTAssertEqual(Self.starts(model), ["2026-09-22T09:00:00Z"])
    }

    /// The first day's answer lands after the second day is picked and before its read starts.
    func testPickingADayEndsTheReadStillOut() async throws {
        let transport = ParityTransport()
        transport.on(.post, Self.route, 200, Self.slots("2026-09-21T09:00:00Z"))
        let first = try Self.firstDay()
        let model = Self.model(transport, startingFrom: first)
        let gate = transport.hold(.post, Self.route)
        let older = Task { await model.loadSlots() }
        while transport.requests.isEmpty {
            await Task.yield()
        }

        model.editDay(first.addingTimeInterval(24 * 60 * 60))
        gate.open()
        await older.value
        guard case .loading = model.slots else {
            return XCTFail("the first day's answer is on screen: \(model.slots)")
        }
    }

    /// A change within the day starts no read, so it must not wait for one.
    func testAChangeWithinTheDayKeepsItsTimes() async throws {
        let transport = ParityTransport()
        transport.on(.post, Self.route, 200, Self.slots("2026-09-21T09:00:00Z"))
        let first = try Self.firstDay()
        let model = Self.model(transport, startingFrom: first)
        await model.loadSlots()
        model.editDay(first.addingTimeInterval(60))
        XCTAssertEqual(Self.starts(model), ["2026-09-21T09:00:00Z"])
    }

    // MARK: - Fixtures

    private static let route = "/scheduling/admin"

    /// The first day's read is held, the second day is picked, read and a time of it chosen, and
    /// only then does the first one answer.
    private static func pickTwoDays(_ transport: ParityTransport) async throws -> SchedulingBookingRescheduleModel {
        let first = try firstDay()
        let model = Self.model(transport, startingFrom: first)
        let gate = transport.hold(.post, route)
        let older = Task { await model.loadSlots() }
        while transport.requests.isEmpty {
            await Task.yield()
        }

        model.editDay(first.addingTimeInterval(24 * 60 * 60))
        await model.loadSlots()
        if case let .ready(rows) = model.slots, let slot = rows.first {
            model.select(slot)
        }
        gate.open()
        await older.value
        XCTAssertEqual(transport.requests.count, 2)
        return model
    }

    private static func firstDay() throws -> Date {
        try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-09-21T12:00:00Z"))
    }

    private static func model(
        _ transport: ParityTransport,
        startingFrom first: Date
    ) -> SchedulingBookingRescheduleModel {
        SchedulingBookingRescheduleModel(
            admin: SchedulingAdminRepository(client: ParityFixtures.client(transport), reportUnknownOp: { _ in }),
            workspaceId: "ws-1",
            bookingId: "bk-1",
            eventTypeSlug: "intro",
            timezone: "America/Toronto",
            startingFrom: first,
            onSaved: { _ in }
        )
    }

    private static func slots(_ start: String) -> String {
        "{\"ok\":true,\"data\":{\"slots\":[{\"start\":\"\(start)\",\"end\":\"2026-09-22T23:00:00Z\"}]}}"
    }

    private static func starts(_ model: SchedulingBookingRescheduleModel) -> [String]? {
        guard case let .ready(rows) = model.slots else { return nil }
        return rows.map(\.start)
    }
}
