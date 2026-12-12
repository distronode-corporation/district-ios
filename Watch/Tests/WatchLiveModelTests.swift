@testable import DistrictAIWatch
import Foundation
import XCTest

/// What a call in progress, a call's card and a message's long look decide (#154).
@MainActor
final class WatchLiveModelTests: XCTestCase {
    override func tearDown() {
        WatchL10n.phoneLanguage = nil
        super.tearDown()
    }

    // MARK: - A call in progress

    /// ⚠️ ANOTHER CALL'S TRANSCRIPT IS NOT THIS ONE'S: a screen left behind draws none of it.
    func testAnotherCallsTranscriptIsNotShown() {
        let other = WatchLiveCall(id: "c_other", workspaceId: "ws_1", caller: "Jean", startedAt: nil, canWhisper: true)
        let screen = LiveCallScreen(call: Self.call(), transcript: Self.transcript(for: other), writes: [:])
        XCTAssertNil(screen.transcript)
        XCTAssertEqual(screen.phase, .connecting)
        XCTAssertFalse(screen.showsWaiting)
        XCTAssertNil(screen.failure)
    }

    func testEachPhaseHasItsStatus() {
        let statuses: [WatchLivePhase: String] = [
            .connecting: "Connecting…",
            .live: "Live",
            .ended: "Call ended",
            .unavailable: "No live transcript for this call.",
        ]
        for (phase, text) in statuses {
            var transcript = Self.transcript()
            transcript.phase = phase
            let screen = LiveCallScreen(call: Self.call(), transcript: transcript, writes: [:])
            XCTAssertEqual(screen.statusText, text, "\(phase)")
            // ⚠️ THE WAVEFORM AND THE ACCENT ONLY WHILE LIVE.
            XCTAssertEqual(screen.isLive, phase == .live, "\(phase)")
            XCTAssertEqual(screen.statusSymbol, phase == .live ? "waveform" : "phone", "\(phase)")
        }
    }

    func testNoTranscriptYetIsConnecting() {
        let screen = LiveCallScreen(call: Self.call(), transcript: nil, writes: [:])
        XCTAssertEqual(screen.statusText, WatchCopy.liveConnecting)
        XCTAssertFalse(screen.showsIncomplete)
        XCTAssertNil(screen.receipt)
    }

    func testTheStatusFollowsThePhonesFrench() {
        WatchL10n.phoneLanguage = "fr-CA"
        var transcript = Self.transcript()
        transcript.phase = .live
        XCTAssertEqual(LiveCallScreen(call: Self.call(), transcript: transcript, writes: [:]).statusText, "En direct")
    }

    /// ⛔ SAID, NOT IMPLIED, and "not reachable" also says what to do.
    func testAFailureIsSaidAndOnlyUnreachableHasADetail() {
        var transcript = Self.transcript()
        transcript.failure = WatchCopy.iphoneNotReachable
        let unreachable = LiveCallScreen(call: Self.call(), transcript: transcript, writes: [:])
        XCTAssertEqual(unreachable.failure, "iPhone not reachable")
        XCTAssertEqual(unreachable.failureDetail, "Keep your iPhone nearby and try again.")

        transcript.failure = "The phone could not join the call."
        let other = LiveCallScreen(call: Self.call(), transcript: transcript, writes: [:])
        XCTAssertEqual(other.failure, "The phone could not join the call.")
        XCTAssertNil(other.failureDetail)

        transcript.failure = nil
        XCTAssertNil(LiveCallScreen(call: Self.call(), transcript: transcript, writes: [:]).failureDetail)
    }

    func testMissedLinesAreSaid() {
        var transcript = Self.transcript()
        transcript.complete = false
        XCTAssertTrue(LiveCallScreen(call: Self.call(), transcript: transcript, writes: [:]).showsIncomplete)
        transcript.complete = true
        XCTAssertFalse(LiveCallScreen(call: Self.call(), transcript: transcript, writes: [:]).showsIncomplete)
    }

    /// "Nothing has been said yet" only while nothing has, on a call that has a transcript.
    func testWaitingOnlyBeforeTheFirstWords() {
        var transcript = Self.transcript()
        XCTAssertTrue(LiveCallScreen(call: Self.call(), transcript: transcript, writes: [:]).showsWaiting)

        transcript.interim = Self.line("s0", text: "Bonj")
        XCTAssertFalse(LiveCallScreen(call: Self.call(), transcript: transcript, writes: [:]).showsWaiting)

        transcript.interim = nil
        transcript.lines = [Self.line("s1", text: "Bonjour.")]
        XCTAssertFalse(LiveCallScreen(call: Self.call(), transcript: transcript, writes: [:]).showsWaiting)

        transcript.lines = []
        transcript.phase = .unavailable
        XCTAssertFalse(LiveCallScreen(call: Self.call(), transcript: transcript, writes: [:]).showsWaiting)
    }

    /// ⛔ NO STEERING FOR A VIEWER, AND NONE ONCE THE CALL HAS ENDED.
    func testSteeringIsOfferedOnlyToAWhispererOnACallThatHasNotEnded() {
        XCTAssertTrue(LiveCallScreen(call: Self.call(), transcript: nil, writes: [:]).offersSteering)
        var transcript = Self.transcript()
        transcript.phase = .live
        XCTAssertTrue(LiveCallScreen(call: Self.call(), transcript: transcript, writes: [:]).offersSteering)
        transcript.phase = .ended
        XCTAssertFalse(LiveCallScreen(call: Self.call(), transcript: transcript, writes: [:]).offersSteering)
        XCTAssertFalse(LiveCallScreen(call: Self.call(canWhisper: false), transcript: nil, writes: [:]).offersSteering)
    }

    func testSteeringWaitsOnlyOnThisCallsNote() {
        let call = Self.call()
        XCTAssertEqual(LiveCallScreen(call: call, transcript: nil, writes: [:]).whisperKey, WriteKey.whisper("c_live"))
        XCTAssertTrue(
            LiveCallScreen(call: call, transcript: nil, writes: [WriteKey.whisper("c_live"): .sending]).steeringDisabled
        )
        XCTAssertFalse(
            LiveCallScreen(call: call, transcript: nil, writes: [WriteKey.whisper("c_live"): .unreachable])
                .steeringDisabled
        )
        XCTAssertFalse(
            LiveCallScreen(call: call, transcript: nil, writes: [WriteKey.whisper("c_other"): .sending])
                .steeringDisabled
        )
    }

    func testTheReceiptIsThisCallsAndIsAnnouncedWhole() {
        var transcript = Self.transcript()
        transcript.receipt = WatchWhisperReceipt(applied: true, headline: "Used.", detail: "“We can come at 9.”")
        let screen = LiveCallScreen(call: Self.call(), transcript: transcript, writes: [:])
        XCTAssertEqual(screen.receipt?.symbol, "checkmark.circle")
        XCTAssertEqual(screen.receipt?.announcement, "Used. “We can come at 9.”")

        let notUsed = WatchWhisperReceipt(applied: false, headline: "Not used.", detail: nil)
        XCTAssertEqual(notUsed.symbol, "exclamationmark.circle")
        XCTAssertEqual(notUsed.announcement, "Not used.")
        XCTAssertEqual(WatchWhisperReceipt(applied: false, headline: "", detail: nil).announcement, "")
    }

    // MARK: - A call's card

    /// ⚠️ THE SNAPSHOT'S ROW FIRST, so the card opens on something at once.
    func testBeforeTheCardTheSnapshotsRowIsShown() {
        for state in [nil, WatchCardState.loading] {
            let screen = CallCardScreen(state: state, seed: Self.seed())
            XCTAssertEqual(screen.summary, .loading)
            XCTAssertEqual(screen.caller, "Marie Tremblay")
            XCTAssertEqual(screen.direction, "Inbound")
            XCTAssertEqual(screen.fields, [
                WatchField(label: "When", value: "Oct 23, 2026 at 2:05 PM"),
                WatchField(label: "Outcome", value: "Completed"),
                WatchField(label: "Duration", value: "3m 12s"),
            ])
            XCTAssertEqual(screen.actionItems, [])
            XCTAssertFalse(screen.offersCallBack)
        }
    }

    /// The card's caller, time and outcome win over the snapshot's; direction and duration
    /// are the snapshot's alone.
    func testTheCardWinsWhereItSaysSomething() {
        let screen = CallCardScreen(state: .card(Self.card(), asking: false), seed: Self.seed())
        XCTAssertEqual(screen.caller, "M. Tremblay")
        XCTAssertEqual(screen.direction, "Inbound")
        XCTAssertEqual(screen.fields.map(\.value), ["Oct 23, 2026 at 2:06 PM", "Completed · Transferred", "3m 12s"])
        XCTAssertEqual(screen.summary, .text("Leaking water heater."))
        XCTAssertEqual(screen.actionItems, ["• Confirm tomorrow's visit"])
        XCTAssertTrue(screen.offersCallBack)
    }

    /// A tapped call notification has no snapshot row: only what the card says.
    func testWithNoSeedOnlyTheCardIsShown() {
        let screen = CallCardScreen(state: .card(Self.card(), asking: false), seed: nil)
        XCTAssertNil(screen.direction)
        XCTAssertEqual(screen.fields.map(\.label), ["When", "Outcome"])

        let empty = CallCardScreen(state: nil, seed: nil)
        XCTAssertNil(empty.caller)
        XCTAssertNil(empty.direction)
        XCTAssertEqual(empty.fields, [])
    }

    func testAPendingSummaryIsOnItsWayOnlyWhileThePhoneIsAsking() {
        var card = Self.card()
        card.summary = nil
        card.summaryPending = true
        XCTAssertEqual(CallCardScreen(state: .card(card, asking: true), seed: nil).summary, .pending)
        XCTAssertEqual(
            CallCardScreen(state: .card(card, asking: false), seed: nil).summary,
            .note(WatchCopy.noSummary)
        )
    }

    func testNoSummarySaysThePhonesReasonOrTheGenericSentence() {
        var card = Self.card()
        card.summary = nil
        card.summaryNote = "Too short to summarize."
        XCTAssertEqual(
            CallCardScreen(state: .card(card, asking: true), seed: nil).summary,
            .note("Too short to summarize.")
        )
        card.summaryNote = nil
        XCTAssertEqual(
            CallCardScreen(state: .card(card, asking: true), seed: nil).summary,
            .note("No AI summary for this call.")
        )
        WatchL10n.phoneLanguage = "fr-CA"
        XCTAssertEqual(
            CallCardScreen(state: .card(card, asking: true), seed: nil).summary,
            .note("Aucun résumé IA pour cet appel.")
        )
    }

    /// A failure is the whole screen without a row, and a footnote beside one.
    func testAFailureIsEmphasizedOnlyWhenNothingElseIsShown() {
        XCTAssertEqual(
            CallCardScreen(state: .failed("Update District AI on your iPhone."), seed: nil).summary,
            .failed("Update District AI on your iPhone.", emphasized: true)
        )
        let withSeed = CallCardScreen(state: .failed("Could not load."), seed: Self.seed())
        XCTAssertEqual(withSeed.summary, .failed("Could not load.", emphasized: false))
        XCTAssertEqual(withSeed.caller, "Marie Tremblay")
        XCTAssertFalse(withSeed.offersCallBack)
    }

    /// ⛔ "CALL BACK" ONLY WHEN THE CARD SAYS SO.
    func testCallBackOnlyWhenTheCardAllowsIt() {
        var card = Self.card()
        card.canCallBack = false
        XCTAssertFalse(CallCardScreen(state: .card(card, asking: false), seed: Self.seed()).offersCallBack)
    }

    func testEveryActionItemIsABulletEvenARepeatedOrEmptyOne() {
        var card = Self.card()
        card.actionItems = ["Call back", "Call back", ""]
        XCTAssertEqual(
            CallCardScreen(state: .card(card, asking: false), seed: nil).actionItems,
            ["• Call back", "• Call back", "• "]
        )
    }

    // MARK: - A message's long look

    func testTheLongLookNamesTheSenderOrFallsBackToTheTitle() {
        XCTAssertEqual(MessageLongLook(title: "New message · Avery", body: "").heading, "Avery")
        XCTAssertEqual(MessageLongLook(title: "New message", body: "").heading, "New message")
        XCTAssertEqual(MessageLongLook(title: "New message · ", body: "").heading, "New message · ")
        XCTAssertEqual(MessageLongLook(title: "Nouveau message · Élise", body: "").heading, "Élise")
    }

    // MARK: - Fixtures

    static func call(canWhisper: Bool = true) -> WatchLiveCall {
        WatchLiveCall(
            id: "c_live",
            workspaceId: "ws_1",
            caller: "Marie Tremblay",
            startedAt: nil,
            canWhisper: canWhisper
        )
    }

    static func transcript() -> WatchLiveTranscript {
        transcript(for: call())
    }

    static func transcript(for call: WatchLiveCall) -> WatchLiveTranscript {
        WatchLiveTranscript(call: call)
    }

    static func line(_ id: String, text: String) -> WatchLiveLine {
        WatchLiveLine(id: id, epoch: 1, index: 0, speaker: "Caller", fromCaller: true, text: text)
    }

    static func seed() -> WatchSnapshot.Call {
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

    static func card() -> WatchCallCard {
        WatchCallCard(
            callId: "c1",
            workspaceId: "ws_1",
            caller: "M. Tremblay",
            outcome: "Completed · Transferred",
            time: "Oct 23, 2026 at 2:06 PM",
            summary: "Leaking water heater.",
            summaryPending: false,
            summaryNote: nil,
            actionItems: ["Confirm tomorrow's visit"],
            inProgress: false,
            canCallBack: true
        )
    }
}
