import CallKit
@testable import DistrictAI
import DistrictAuthCore
import DistrictCall
import DistrictModel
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
        IncomingCallHost.model = model(provider: provider)
    }

    override func tearDown() async throws {
        IncomingCallHost.model = appsOwnModel
        UITestSession.inProcess = nil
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
            IncomingCallHost.model = model(provider: provider)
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

    /// CallKit answers a report when it likes, so the caller can hang up first. The call never rings.
    func testACancelBeforeCallKitAnswersEndsTheCallWithoutARing() async {
        let tasks = FakeBackgroundTasks()
        IncomingCallHost.model = model(provider: provider, backgroundTasks: tasks)
        push(Self.ring("call_1"))
        _ = await IncomingCallHost.model?.ringCancelled(Self.callEnded)
        XCTAssertTrue(provider.ended.isEmpty, "CallKit has not answered yet")

        provider.answer()
        await waitUntil { !provider.ended.isEmpty }
        XCTAssertEqual(provider.ended, [provider.reported[0]: .remoteEnded])
        XCTAssertNil(IncomingCallHost.model?.callUUID)
        XCTAssertEqual(IncomingCallHost.model?.state.phase, .idle)
        XCTAssertTrue(tasks.begun.isEmpty, "nothing is looked up for it")
        await theNextCallRings()
    }

    /// ⚠️ THE CANCEL'S TASK IS STARTED AFTER CALLKIT'S ANSWER AND BEFORE THE RING'S, and the main actor
    /// runs them in that order. The two checks in it prove that it ran in between.
    func testACancelJustAfterCallKitsAnswerEndsTheRing() async {
        push(Self.ring("call_1"))
        provider.answer()
        await Task { @MainActor in
            XCTAssertNotNil(IncomingCallHost.model?.callUUID, "CallKit has answered")
            XCTAssertEqual(IncomingCallHost.model?.state.phase, .idle, "the ring is not set yet")
            _ = await IncomingCallHost.model?.ringCancelled(Self.callEnded)
        }.value

        await waitUntil { !provider.ended.isEmpty }
        await waitUntil { IncomingCallHost.model?.state.phase == .idle }
        XCTAssertEqual(provider.ended, [provider.reported[0]: .remoteEnded])
        XCTAssertNil(IncomingCallHost.model?.callUUID)
        await theNextCallRings()
    }

    /// ⛔ MATCHED ON THE CALL: a cancel for another one that comes too early stops nothing.
    func testAnEarlyCancelForAnotherCallLeavesTheRing() async {
        push(Self.ring("call_2"))
        _ = await IncomingCallHost.model?.ringCancelled(Self.callEnded)
        provider.answer()
        await waitUntil { IncomingCallHost.model?.state.phase == .ringing }
        XCTAssertTrue(provider.ended.isEmpty)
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

    // MARK: - What is asked once CallKit has the call

    func testACallThatFindsNoSessionIsReportedAndThenEnded() async throws {
        let store = KeychainTokenStore(accessGroup: nil, items: MemoryKeychain())
        try await store.write(Self.session)
        try await store.clear()
        IncomingCallHost.model = model(provider: provider, store: store)

        push(Self.ring("call_1"))
        XCTAssertEqual(provider.reported.count, 1)
        XCTAssertTrue(provider.ended.isEmpty)
        provider.answer()
        await waitUntil { !provider.ended.isEmpty }
        XCTAssertEqual(Array(provider.ended.keys), provider.reported)
        XCTAssertEqual(IncomingCallHost.model?.state.phase, .ended(.declined))
    }

    /// ⛔ "Could not read it" is not "there is none".
    func testACallKeepsRingingWhenTheSessionCannotBeRead() async {
        let store = KeychainTokenStore(accessGroup: nil, items: UnreadableKeychain())
        let tasks = FakeBackgroundTasks()
        IncomingCallHost.model = model(provider: provider, store: store, backgroundTasks: tasks)

        push(Self.ring("call_1"))
        provider.answer()
        await waitUntil { !tasks.ended.isEmpty }
        await waitUntil { IncomingCallHost.model?.state.phase == .ringing }
        try? await Task.sleep(for: .milliseconds(100))
        XCTAssertTrue(provider.ended.isEmpty)
        XCTAssertEqual(IncomingCallHost.model?.state.phase, .ringing)
    }

    /// ⛔ THE CALLER HANGING UP CANCELS THE LOOKUP AND NOT THE REFRESH, so the time in the
    /// background is held until the refresh has its answer.
    func testTheSessionRefreshIsKeptAliveWhenTheCallerHangsUpFirst() async {
        let refresh = HeldRefreshClient()
        let tasks = FakeBackgroundTasks()
        let store = InMemoryTokenStore(session: Self.session)
        IncomingCallHost.model = model(provider: provider, store: store, refresh: refresh, backgroundTasks: tasks)

        push(Self.ring("call_1"))
        provider.answer()
        await waitUntil { refresh.isWaiting }
        XCTAssertEqual(tasks.begun.count, 1)

        _ = await IncomingCallHost.model?.ringCancelled(Self.callEnded)
        try? await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(provider.ended.count, 1)
        XCTAssertTrue(tasks.ended.isEmpty)

        refresh.answer()
        await waitUntil { !tasks.ended.isEmpty }
        XCTAssertEqual(tasks.ended, tasks.begun)
    }

    /// ⚠️ iOS may take the time back first. It is given back once, and the call rings on.
    func testTheCallKeepsRingingWhenTheBackgroundTimeRunsOut() async {
        let refresh = HeldRefreshClient()
        let tasks = FakeBackgroundTasks()
        let store = InMemoryTokenStore(session: Self.session)
        IncomingCallHost.model = model(provider: provider, store: store, refresh: refresh, backgroundTasks: tasks)

        push(Self.ring("call_1"))
        provider.answer()
        await waitUntil { refresh.isWaiting }
        tasks.expireAll()
        XCTAssertEqual(tasks.ended, tasks.begun)

        refresh.answer()
        try? await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(tasks.begun.count, 1)
        XCTAssertEqual(tasks.ended, tasks.begun, "ended once, not again when the lookup is done")
        XCTAssertTrue(provider.ended.isEmpty)
        XCTAssertEqual(IncomingCallHost.model?.state.phase, .ringing)
    }

    func testTheCallersNameIsShownOnceTheSessionAnswers() async throws {
        let container = try await signedIn(FixtureTransport([
            "/api/district/calls/call_1": .json("""
            {"success":true,"call":{"id":"call_1","type":"inbound","number":"+15555550100",\
            "from":"+15555550100","status":"ringing","duration":"0s","time":"t","aiSummary":"",\
            "transcript":"","callerName":"Ada Lovelace","summary":"","createdAt":"2026-10-06T14:30:00.000Z"}}
            """),
        ]))
        let tasks = FakeBackgroundTasks()
        let calls = CallStack(provider: provider)
        IncomingCallHost.model = IncomingCallModel(container: container, calls: calls, backgroundTasks: tasks)

        push(Self.ring("call_1"))
        provider.answer()
        await waitUntil { !provider.names.isEmpty }
        XCTAssertEqual(provider.names, ["Ada Lovelace"])
        XCTAssertEqual(IncomingCallHost.model?.caller?.name, "Ada Lovelace")
        XCTAssertEqual(tasks.ended, tasks.begun)
        XCTAssertEqual(IncomingCallHost.model?.state.phase, .ringing)
    }

    // MARK: - Support

    private static let session = PersistedSession(
        refreshToken: "refresh-1",
        refreshTokenExpiresAt: 4_102_444_800_000,
        deviceId: "device-test"
    )

    /// ⚠️ A STORE THAT CANNOT BE READ UNLESS THE TEST SAYS OTHERWISE, so no test here depends on what
    /// the simulator's own Keychain holds, and none sends a request. The main-actor fakes are made in the
    /// body: a default argument cannot call their initialisers.
    private func model(
        provider: RecordingCallProvider,
        store: any TokenStore = KeychainTokenStore(accessGroup: nil, items: UnreadableKeychain()),
        refresh: HeldRefreshClient? = nil,
        backgroundTasks: (any BackgroundTaskScheduling)? = nil
    ) -> IncomingCallModel {
        IncomingCallModel(
            container: AppContainer(),
            calls: CallStack(provider: provider),
            coordinator: TokenRefreshCoordinator(store: store, refreshClient: refresh ?? HeldRefreshClient()),
            backgroundTasks: backgroundTasks ?? FakeBackgroundTasks()
        )
    }

    /// A container signed in as the snapshot session, once its bearer is available.
    private func signedIn(_ transport: FixtureTransport) async throws -> AppContainer {
        UITestSession.inProcess = ScreenSnapshotTestCase.session
        let container = try AppContainer(
            baseURL: XCTUnwrap(URL(string: "https://ring.invalid")),
            transport: transport
        )
        for _ in 0 ..< 200 {
            if case .available = await container.coordinator.accessToken() {
                return container
            }
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTFail("the session was never adopted")
        return container
    }

    private static let callEnded = RingCancel(workspaceId: "ws_1", callId: "call_1", reason: .callEnded)

    /// The call that was cancelled left nothing behind.
    private func theNextCallRings() async {
        push(Self.ring("call_2"))
        provider.answer()
        await waitUntil { IncomingCallHost.model?.state.phase == .ringing }
        XCTAssertEqual(IncomingCallHost.model?.state.callID?.rawValue, "call_2")
        XCTAssertEqual(provider.ended.count, 1)
    }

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

/// A ``MemoryKeychain`` before the first unlock.
private final class UnreadableKeychain: MemoryKeychain, @unchecked Sendable {
    override func load(account _: String) throws -> Data? {
        throw KeychainTokenStoreError.status(errSecInteractionNotAllowed)
    }
}

/// A refresh that waits until the test answers it.
@MainActor
private final class HeldRefreshClient: RefreshClient {
    private var waiting: CheckedContinuation<Void, Never>?

    var isWaiting: Bool {
        waiting != nil
    }

    func refresh(refreshToken _: String) async -> RefreshResult {
        await withCheckedContinuation { waiting = $0 }
        return .rateLimited
    }

    func answer() {
        waiting?.resume()
        waiting = nil
    }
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
    private(set) var names: [String?] = []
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

    func reportCall(with _: UUID, updated update: CXCallUpdate) {
        names.append(update.localizedCallerName)
    }

    func reportCall(with UUID: UUID, endedAt _: Date?, reason endedReason: CXCallEndedReason) {
        ended[UUID] = endedReason
    }

    func reportOutgoingCall(with _: UUID, startedConnectingAt _: Date?) {}

    func reportOutgoingCall(with _: UUID, connectedAt _: Date?) {}
}
