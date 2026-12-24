import CallKit
@testable import DistrictAI
import DistrictCall
import PushKit
import UIKit
import XCTest

/// A VoIP push that finds the app closed, or in the background with nothing on screen.
///
/// ⛔ THE RULE UNDER TEST IS APPLE'S: PushKit's callback must itself report the call to CallKit, or
/// iOS ends the app, and after some of those it stops delivering the pushes. So every case asks
/// what CallKit was told by the time the callback RETURNED, with no view anywhere.
///
/// ⚠️ THE CALLBACK IS CALLED DIRECTLY AND CALLKIT IS A RECORDER, because a simulator receives no
/// VoIP push and never answers `reportNewIncomingCall`. That iOS launches the app, rings and
/// connects is for a device.
@MainActor
final class BackgroundRingTests: XCTestCase {
    private let provider = RecordingCallProvider()
    private lazy var handler = VoIPPushHandler()
    private var appsOwnModel: IncomingCallModel?

    override func setUp() async throws {
        appsOwnModel = IncomingCallHost.model
        IncomingCallHost.model = IncomingCallModel(container: AppContainer(), calls: CallStack(provider: provider))
    }

    override func tearDown() async throws {
        IncomingCallHost.model = appsOwnModel
    }

    /// ⛔ `init` ALONE. A launch for a push has no scene, so `body` and `onAppear` never run.
    func testTheAppsStartIsEnoughForAPushToFindTheCallModel() {
        IncomingCallHost.model = nil
        _ = DistrictApp()
        XCTAssertNotNil(IncomingCallHost.model)
    }

    func testTheCallIsReportedBeforeTheCallbackReturns() {
        push(Self.ring("call_1"))
        XCTAssertEqual(provider.reported.count, 1)
    }

    /// ⚠️ A payload this build cannot read is a VoIP push like any other: reported, then ended.
    func testAnUnreadablePushIsReportedAndThenEnded() async {
        push(["type": "something_new"])
        XCTAssertEqual(provider.reported.count, 1)
        XCTAssertTrue(provider.ended.isEmpty)

        provider.answer()
        await waitUntil { !provider.ended.isEmpty }
        XCTAssertEqual(provider.ended[provider.reported[0]], .failed)
    }

    /// ⛔ PUSHKIT'S COMPLETION RUNS ONCE, AND NOT BEFORE CALLKIT HAS ANSWERED. A refusal (Do Not
    /// Disturb) is an answer, and it leaves the ring in the app.
    func testTheCompletionRunsOnceAfterCallKitAnswersEvenWithARefusal() async {
        for refusal in [nil, CXErrorCodeIncomingCallError(.filteredByDoNotDisturb)] {
            let calls = CallStack(provider: provider)
            IncomingCallHost.model = IncomingCallModel(container: AppContainer(), calls: calls)
            let completions = Counter()
            push(Self.ring("call_1"), completions)
            XCTAssertEqual(completions.count, 0)

            provider.answer(refusal)
            await waitUntil { completions.count > 0 }
            await waitUntil { IncomingCallHost.model?.state.phase == .ringing }
            XCTAssertEqual(completions.count, 1)
        }
    }

    /// The caller hung up while the phone was still ringing in a pocket.
    func testACancelWithNothingOnScreenEndsTheRing() async {
        push(Self.ring("call_1"))
        provider.answer()
        await waitUntil { IncomingCallHost.model?.state.phase == .ringing }

        let cancel = ["type": "call_ring_cancelled", "workspaceId": "ws_1", "callId": "call_1", "reason": "call_ended"]
        let finished = expectation(description: "the background fetch is finished")
        AppDelegate().application(.shared, didReceiveRemoteNotification: cancel) { result in
            XCTAssertEqual(result, .newData)
            finished.fulfill()
        }
        await fulfillment(of: [finished], timeout: 5)
        XCTAssertEqual(provider.ended[provider.reported[0]], .remoteEnded)
    }

    func testASecondPushDuringARingIsReportedAndLeavesTheFirstRinging() async {
        push(Self.ring("call_1"))
        provider.answer()
        await waitUntil { IncomingCallHost.model?.state.phase == .ringing }

        push(Self.ring("call_2"))
        XCTAssertEqual(provider.reported.count, 2)
        provider.answer()
        await waitUntil { !provider.ended.isEmpty }
        XCTAssertEqual(provider.ended, [provider.reported[1]: .failed])
        XCTAssertEqual(IncomingCallHost.model?.state.callID?.rawValue, "call_1")
        XCTAssertEqual(IncomingCallHost.model?.state.phase, .ringing)
    }

    // MARK: - Support

    private static func ring(_ callId: String) -> [String: String] {
        ["type": "incoming_call", "workspaceId": "ws_1", "callId": callId]
    }

    private func push(_ fields: [String: String], _ completions: Counter = Counter()) {
        handler.pushRegistry(
            PKPushRegistry(queue: .main),
            didReceiveIncomingPushWith: StubPushPayload(fields),
            for: .voIP
        ) {
            completions.count += 1
        }
    }
}

/// ⚠️ A class, so the callback's closure and the test read the same number.
private final class Counter {
    var count = 0
}

private final class StubPushPayload: PKPushPayload {
    private let fields: [String: String]

    init(_ fields: [String: String]) {
        self.fields = fields
        super.init()
    }

    override var dictionaryPayload: [AnyHashable: Any] {
        fields
    }
}

/// What CallKit was told, in order. It answers a report only when the test says so.
private final class RecordingCallProvider: CallProvider {
    private(set) var reported: [UUID] = []
    private(set) var ended: [UUID: CXCallEndedReason] = [:]
    private var waiting: [@Sendable ((any Error)?) -> Void] = []

    func answer(_ error: (any Error)? = nil) {
        let answers = waiting
        waiting = []
        for answer in answers {
            answer(error)
        }
    }

    func setDelegate(_: (any CXProviderDelegate)?, queue _: DispatchQueue?) {}

    func reportNewIncomingCall(
        with UUID: UUID,
        update _: CXCallUpdate,
        completion: @escaping @Sendable ((any Error)?) -> Void
    ) {
        reported.append(UUID)
        waiting.append(completion)
    }

    func reportCall(with _: UUID, updated _: CXCallUpdate) {}

    func reportCall(with UUID: UUID, endedAt _: Date?, reason endedReason: CXCallEndedReason) {
        ended[UUID] = endedReason
    }

    func reportOutgoingCall(with _: UUID, startedConnectingAt _: Date?) {}

    func reportOutgoingCall(with _: UUID, connectedAt _: Date?) {}
}
