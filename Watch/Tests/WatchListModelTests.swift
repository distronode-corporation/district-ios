@testable import DistrictAIWatch
import Foundation
import XCTest

/// What Recent calls, a call's detail, the Inbox and a thread decide (#154).
@MainActor
final class WatchListModelTests: XCTestCase {
    override func tearDown() {
        WatchL10n.phoneLanguage = nil
        super.tearDown()
    }

    // MARK: - Recent calls

    func testARowSaysTheOutcomeAndTheTime() {
        XCTAssertEqual(CallsRow.detail(of: Self.call(), relativeTime: "5 min ago"), "Completed · 5 min ago")
        // Nothing to say on either side is still one separator, never a crash.
        var blank = Self.call()
        blank.outcome = ""
        XCTAssertEqual(CallsRow.detail(of: blank, relativeTime: ""), " · ")
    }

    func testARowOpensTheCardInTheSnapshotsWorkspace() {
        XCTAssertEqual(
            CallsRow.destination(of: Self.call(), workspaceId: "ws_1"),
            .callCard(workspaceId: "ws_1", callId: "c1")
        )
    }

    /// No workspace to ask in: the row opens the snapshot's own fields instead.
    func testNoWorkspaceOpensTheSnapshotsFields() {
        XCTAssertNil(CallsRow.destination(of: Self.call(), workspaceId: nil))
    }

    // MARK: - A call's detail

    func testTheDetailShowsWhenOutcomeAndDurationInOrder() {
        XCTAssertEqual(Self.call().detailFields, [
            WatchField(label: "When", value: "Oct 23, 2026 at 2:05 PM"),
            WatchField(label: "Outcome", value: "Completed"),
            WatchField(label: "Duration", value: "3m 12s"),
        ])
    }

    /// ⚠️ A MISSED CALL HAS NO DURATION ROW, rather than an empty one.
    func testACallWithNoDurationHasNoDurationRow() {
        var call = Self.call()
        call.duration = nil
        XCTAssertEqual(call.detailFields.map(\.label), ["When", "Outcome"])
    }

    func testTheDetailFollowsThePhonesFrench() {
        WatchL10n.phoneLanguage = "fr-CA"
        XCTAssertEqual(Self.call().detailFields.map(\.label), ["Date", "Résultat", "Durée"])
    }

    // MARK: - The Inbox

    func testOnlyAnUnreadConversationsDotIsSpoken() {
        XCTAssertEqual(Self.conversation(unread: true).unreadLabel, "Unread")
        XCTAssertEqual(Self.conversation(unread: false).unreadLabel, "")
        WatchL10n.phoneLanguage = "fr-CA"
        XCTAssertEqual(Self.conversation(unread: true).unreadLabel, "Non lue")
    }

    // MARK: - A thread

    /// ⛔ NO REPLY BOX WITHOUT A CHANNEL, AND NO MARK READ ON A READ CONVERSATION.
    func testAThreadOffersOnlyWhatTheServerAllows() {
        let open = ThreadScreen(conversation: Self.conversation(unread: true, canReply: true), writes: [:])
        XCTAssertTrue(open.offersReply)
        XCTAssertTrue(open.offersMarkRead)
        let closed = ThreadScreen(conversation: Self.conversation(unread: false, canReply: false), writes: [:])
        XCTAssertFalse(closed.offersReply)
        XCTAssertFalse(closed.offersMarkRead)
    }

    func testTheKeysAreTheConversations() {
        let thread = ThreadScreen(conversation: Self.conversation(unread: true), writes: [:])
        XCTAssertEqual(thread.replyKey, WriteKey.reply("contact:c_1"))
        XCTAssertEqual(thread.markReadKey, WriteKey.markRead("contact:c_1"))
    }

    /// ⛔ ONE REPLY AT A TIME, and each control waits on its own write only.
    func testEachControlWaitsOnItsOwnWrite() {
        let conversation = Self.conversation(unread: true)
        let replying = ThreadScreen(
            conversation: conversation,
            writes: [WriteKey.reply(conversation.id): .sending]
        )
        XCTAssertTrue(replying.replyDisabled)
        XCTAssertFalse(replying.markReadDisabled)
        let marking = ThreadScreen(
            conversation: conversation,
            writes: [WriteKey.markRead(conversation.id): .sending]
        )
        XCTAssertFalse(marking.replyDisabled)
        XCTAssertTrue(marking.markReadDisabled)
        // Another conversation's write disables nothing here.
        let other = ThreadScreen(conversation: conversation, writes: [WriteKey.reply("addr:1"): .sending])
        XCTAssertFalse(other.replyDisabled)
        XCTAssertFalse(other.markReadDisabled)
    }

    /// ⚠️ A FAILED OR UNREACHABLE REPLY KEEPS THE DRAFT, so the words are not lost.
    func testTheDraftIsClearedOnlyWhenTheReplyWasSent() {
        func clears(_ state: WatchWriteState?) -> Bool {
            ThreadScreen.clearsDraft(after: state, sent: "Hi", draft: "Hi")
        }
        XCTAssertTrue(clears(.succeeded(WatchCopy.replySent)))
        XCTAssertFalse(clears(.succeeded("Marked read")))
        XCTAssertFalse(clears(.failed(title: WatchCopy.replyNotSent, reason: "No.")))
        XCTAssertFalse(clears(.unreachable))
        XCTAssertFalse(clears(.sending))
        XCTAssertFalse(clears(nil))
    }

    /// ⛔ A CANNED REPLY KEEPS A TYPED DRAFT (#194): it sent other words than the box held.
    func testACannedReplyKeepsTheTypedDraft() {
        let sent = WatchWriteState.succeeded(WatchCopy.replySent)
        XCTAssertFalse(ThreadScreen.clearsDraft(after: sent, sent: CannedReply.all[0], draft: "Running late"))
        XCTAssertTrue(ThreadScreen.clearsDraft(after: sent, sent: "Running late", draft: "Running late"))
        // An empty box and a canned reply: nothing to keep, and nothing is cleared either.
        XCTAssertFalse(ThreadScreen.clearsDraft(after: sent, sent: CannedReply.all[0], draft: ""))
    }

    /// The sentence the store writes for a sent reply is the one the thread waits for, in the
    /// language it was written in.
    func testTheDraftIsClearedInFrenchToo() {
        WatchL10n.phoneLanguage = "fr-CA"
        XCTAssertTrue(ThreadScreen.clearsDraft(after: .succeeded("Message envoyé"), sent: "Hi", draft: "Hi"))
        XCTAssertFalse(ThreadScreen.clearsDraft(after: .succeeded("Reply sent"), sent: "Hi", draft: "Hi"))
    }

    func testTheCannedRepliesAreInTheWatchsLanguage() {
        XCTAssertEqual(CannedReply.all.first, "On my way.")
        XCTAssertEqual(CannedReply.all.count, 4)
        XCTAssertEqual(Set(CannedReply.all).count, 4)
        WatchL10n.phoneLanguage = "fr-CA"
        XCTAssertEqual(CannedReply.all.first, "J'arrive.")
    }

    // MARK: - Fixtures

    static func call() -> WatchSnapshot.Call {
        WatchSnapshot.Call(
            id: "c1",
            caller: "Marie Tremblay",
            direction: "Inbound",
            time: "Oct 23, 2026 at 2:05 PM",
            relativeTime: "12 min ago",
            occurredAt: nil,
            outcome: "Completed",
            duration: "3m 12s"
        )
    }

    static func conversation(unread: Bool, canReply: Bool = true) -> WatchSnapshot.Conversation {
        WatchSnapshot.Conversation(
            id: "contact:c_1",
            workspaceId: "ws_1",
            title: "Marie Tremblay",
            preview: "↓ Can you come by tomorrow morning?",
            unread: unread,
            canReply: canReply
        )
    }
}
