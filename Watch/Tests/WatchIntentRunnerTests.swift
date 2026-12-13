@testable import DistrictAIWatch
import Foundation
import XCTest

/// "Set my availability" and "Read my latest message" on the watch (3.2): the switch's own
/// write, the phone asked for the inbox, and a sentence for every outcome.
@MainActor
final class WatchIntentRunnerTests: XCTestCase {
    override func tearDown() {
        WatchL10n.phoneLanguage = nil
        super.tearDown()
    }

    // MARK: - Set my availability

    func testAvailabilityIsTheSwitchsWriteAndSaysSo() async {
        let rig = IntentRig(answer: .reply(.success))

        let off = await rig.runner.setAvailability(false)

        XCTAssertEqual(rig.link.sent, [.setAvailability(workspaceId: "ws_1", available: false)])
        XCTAssertEqual(off, "Calls in Plomberie Desrosiers no longer ring your phone.")
        let on = await rig.runner.setAvailability(true)
        XCTAssertEqual(on, "Calls in Plomberie Desrosiers now ring your phone.")
    }

    /// ⛔ THE ANSWER IS ABOUT THE WRITE THAT WAS SENT: the phone switches workspace while the
    /// intent waits for it, so the write and the sentence are the new workspace's.
    func testAWorkspaceSwitchDuringTheWaitIsAnsweredForTheWorkspaceWritten() async {
        let rig = IntentRig(answer: .reply(.failure("Refused in Toitures Gagnon.")))
        var other = WatchStoreTests.snapshot()
        other.workspace = .init(id: "ws_2", name: "Toitures Gagnon")
        other.availability = .init(workspaceId: "ws_2", available: false, canToggle: true, note: nil)
        rig.link.onFirstReachabilityRead = { [store = rig.store, other] in store.apply(.snapshot(other)) }

        let refused = await rig.runner.setAvailability(true)

        XCTAssertEqual(rig.link.sent, [.setAvailability(workspaceId: "ws_2", available: true)])
        XCTAssertEqual(refused, "Refused in Toitures Gagnon.")
    }

    func testASwitchDuringTheWaitNamesTheNewWorkspace() async {
        let rig = IntentRig(answer: .reply(.success))
        var other = WatchStoreTests.snapshot()
        other.workspace = .init(id: "ws_2", name: "Toitures Gagnon")
        other.availability = .init(workspaceId: "ws_2", available: false, canToggle: true, note: nil)
        rig.link.onFirstReachabilityRead = { [store = rig.store, other] in store.apply(.snapshot(other)) }

        let said = await rig.runner.setAvailability(true)

        XCTAssertEqual(said, "Calls in Toitures Gagnon now ring your phone.")
    }

    /// The switch went away during the wait (a viewer now): nothing is sent, and the reason is said.
    func testASwitchThatWentAwayDuringTheWaitSendsNothing() async {
        let rig = IntentRig(answer: .reply(.success))
        var viewer = WatchStoreTests.snapshot()
        viewer.availability = .init(workspaceId: "ws_1", available: false, canToggle: false, note: "A viewer.")
        rig.link.onFirstReachabilityRead = { [store = rig.store, viewer] in store.apply(.snapshot(viewer)) }

        let said = await rig.runner.setAvailability(true)

        XCTAssertEqual(said, "A viewer.")
        XCTAssertEqual(rig.link.sent, [])
    }

    /// Signed out, or left with no workspace, during the wait: said as the checks before it say it.
    func testASignOutOrNoWorkspaceDuringTheWaitIsSaidAsSuch() async {
        let signedOut = IntentRig(answer: .reply(.success))
        signedOut.link.onFirstReachabilityRead = { [store = signedOut.store] in
            store.apply(.snapshot(.signedOut(at: Date(timeIntervalSince1970: 1_800_000_000), language: "en")))
        }
        let signedOutSaid = await signedOut.runner.setAvailability(true)
        XCTAssertEqual(signedOutSaid, WatchCopy.openIphone)

        let unscoped = IntentRig(answer: .reply(.success))
        var none = WatchStoreTests.snapshot()
        none.workspace = nil
        none.availability = nil
        unscoped.link.onFirstReachabilityRead = { [store = unscoped.store, none] in store.apply(.snapshot(none)) }
        let unscopedSaid = await unscoped.runner.setAvailability(true)
        XCTAssertEqual(unscopedSaid, WatchCopy.noWorkspace)

        let unknown = IntentRig(answer: .reply(.success))
        var unread = WatchStoreTests.snapshot()
        unread.availability = nil
        unknown.link.onFirstReachabilityRead = { [store = unknown.store, unread] in store.apply(.snapshot(unread)) }
        let unknownSaid = await unknown.runner.setAvailability(true)
        XCTAssertEqual(unknownSaid, WatchCopy.availabilityUnreadable)

        XCTAssertEqual(signedOut.link.sent + unscoped.link.sent + unknown.link.sent, [])
    }

    func testARefusalIsThePhonesSentence() async {
        let rig = IntentRig(answer: .reply(.failure("You are a viewer.")))

        let sentence = await rig.runner.setAvailability(true)

        XCTAssertEqual(sentence, "You are a viewer.")
    }

    func testAnUnreachablePhoneIsSaidAfterTheWait() async {
        let rig = IntentRig(reachable: false, answer: .reply(.success))

        let sentence = await rig.runner.setAvailability(true)

        XCTAssertEqual(sentence, WatchCopy.iphoneNotReachable)
        XCTAssertEqual(rig.link.sent, [])
    }

    /// ⛔ A REASON IS SAID AND NOTHING IS SENT.
    func testAReasonIsSaidAndNothingIsSent() async {
        var snapshot = WatchStoreTests.snapshot()
        snapshot.availability = .init(workspaceId: "ws_1", available: false, canToggle: false, note: "A viewer.")
        let rig = IntentRig(answer: .reply(.success), snapshot: snapshot)

        let sentence = await rig.runner.setAvailability(true)

        XCTAssertEqual(sentence, "A viewer.")
        XCTAssertEqual(rig.link.sent, [])
    }

    func testNothingToActOnIsSaid() async {
        let empty = IntentRig(answer: .reply(.success), snapshot: nil)
        let waiting = await empty.runner.setAvailability(true)
        let waitingLatest = await empty.runner.latestMessage()
        XCTAssertEqual(waiting, WatchCopy.openIphone)
        XCTAssertEqual(waitingLatest, WatchCopy.openIphone)

        var noWorkspace = WatchStoreTests.snapshot()
        noWorkspace.workspace = nil
        let unscoped = IntentRig(answer: .reply(.success), snapshot: noWorkspace)
        let unscopedAvailability = await unscoped.runner.setAvailability(true)
        let unscopedLatest = await unscoped.runner.latestMessage()
        XCTAssertEqual(unscopedAvailability, WatchCopy.noWorkspace)
        XCTAssertEqual(unscopedLatest, WatchCopy.noWorkspace)

        var unknown = WatchStoreTests.snapshot()
        unknown.availability = nil
        let unread = await IntentRig(answer: .reply(.success), snapshot: unknown).runner.setAvailability(true)
        XCTAssertEqual(unread, WatchCopy.availabilityUnreadable)
        XCTAssertEqual(empty.link.sent + unscoped.link.sent, [])
    }

    // MARK: - Read my latest message

    func testTheLatestMessageIsAskedOfThePhoneAndSaid() async {
        let rig = IntentRig(answer: .reply(.latest(WatchStoreTests.snapshot().conversations?.first)))

        let sentence = await rig.runner.latestMessage()

        XCTAssertEqual(rig.link.sent, [.latestMessage(workspaceId: "ws_1")])
        XCTAssertEqual(sentence, "Latest message · Marie Tremblay: Can you come by tomorrow?")
    }

    func testAReplyAnEmptyInboxAndEachFailureAreSaid() async {
        let row = WatchSnapshot.Conversation(
            id: "contact:c_1", workspaceId: "ws_1", title: "Marie Tremblay", preview: "↑ See you then.",
            unread: false, canReply: true
        )
        let sent = await IntentRig(answer: .reply(.latest(row))).runner.latestMessage()
        let empty = await IntentRig(answer: .reply(.latest(nil))).runner.latestMessage()
        let old = await IntentRig(answer: .reply(.failure("Update District AI."))).runner.latestMessage()
        let silent = await IntentRig(answer: .noAnswer).runner.latestMessage()
        let gone = await IntentRig(answer: .unreachable).runner.latestMessage()
        let away = await IntentRig(reachable: false, answer: .reply(.success)).runner.latestMessage()

        XCTAssertEqual(sent, "Your latest reply · Marie Tremblay: See you then.")
        XCTAssertEqual(empty, "There are no messages in your inbox.")
        XCTAssertEqual(old, "Update District AI.")
        XCTAssertEqual(silent, WatchCopy.iphoneDidNotAnswer)
        XCTAssertEqual(gone, WatchCopy.iphoneNotReachable)
        XCTAssertEqual(away, WatchCopy.iphoneNotReachable)
    }

    func testTheSentencesFollowThePhonesFrench() async {
        var snapshot = WatchStoreTests.snapshot()
        snapshot.language = "fr-CA"
        let rig = IntentRig(answer: .reply(.latest(snapshot.conversations?.first)), snapshot: snapshot)

        let sentence = await rig.runner.latestMessage()

        XCTAssertEqual(sentence, "Dernier message · Marie Tremblay\u{00A0}: Can you come by tomorrow?")
    }
}

// MARK: - Fakes

@MainActor
private final class IntentPhoneLink: PhoneLinking {
    private let reachable: Bool
    let answer: PhoneAnswer
    private(set) var sent: [WatchAction] = []
    /// Runs once, at the first reachability read: the intent's wait for the phone.
    var onFirstReachabilityRead: (@MainActor () -> Void)?

    var isReachable: Bool {
        if let hook = onFirstReachabilityRead {
            onFirstReachabilityRead = nil
            hook()
        }
        return reachable
    }

    init(reachable: Bool, answer: PhoneAnswer) {
        self.reachable = reachable
        self.answer = answer
    }

    func activate(
        onReading _: @escaping @MainActor @Sendable (WatchSnapshotReading) -> Void,
        onReachable _: @escaping @MainActor @Sendable () -> Void
    ) {}

    func send(_ request: WatchRequest) async -> PhoneAnswer {
        sent.append(request.action)
        return answer
    }
}

@MainActor
private struct NoPersistence: SnapshotPersisting {
    func load() -> Data? {
        nil
    }

    func save(_: Data) {}
}

@MainActor
private struct NoComplication: ComplicationPublishing {
    func publish(_: ComplicationState) {}
}

@MainActor
private struct IntentRig {
    let link: IntentPhoneLink
    let store: WatchStore
    let runner: WatchIntentRunner

    init(reachable: Bool = true, answer: PhoneAnswer, snapshot: WatchSnapshot? = WatchStoreTests.snapshot()) {
        link = IntentPhoneLink(reachable: reachable, answer: answer)
        store = WatchStore(link: link, persistence: NoPersistence(), complication: NoComplication())
        if let snapshot {
            store.apply(.snapshot(snapshot))
        }
        runner = WatchIntentRunner(store: store, link: link, reachabilityWait: .milliseconds(150))
    }
}
