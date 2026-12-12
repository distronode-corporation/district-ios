@testable import DistrictAI
import Foundation
import XCTest

/// What the call's Live Activity shows, decided in the shared code so it can be tested here
/// (#155): the caller, the status and the latest line in both languages, the glyph and the
/// clock. The widget extension only draws these.
final class CallActivityContentTests: XCTestCase {
    private typealias State = DistrictCallActivityAttributes.ContentState

    private static let started = "2026-10-25T14:03:00.000Z"
    private static let ended = "2026-10-25T14:09:30Z"

    private static func content(
        _ state: State,
        attributesCaller: String = "Marie Tremblay",
        stale: Bool = false
    ) -> CallActivityContent {
        CallActivityContent(
            attributes: DistrictCallActivityAttributes(workspaceId: "ws_1", callId: "c1", callerName: attributesCaller),
            state: state,
            stale: stale
        )
    }

    // MARK: - The caller

    /// ⚠️ A NAME THE STATE CARRIES WINS: it was resolved after the start.
    func testTheStatesNameWinsOverTheStartsName() {
        let call = Self.content(State(phase: .aiAnswering, startedAt: Self.started, callerName: "  Jean Lavoie \n"))
        XCTAssertEqual(call.caller, "Jean Lavoie")
    }

    func testABlankStateNameFallsBackToTheStartsName() {
        XCTAssertEqual(
            Self.content(State(phase: .ringing, startedAt: Self.started, callerName: " \n\t")).caller,
            "Marie Tremblay"
        )
        XCTAssertEqual(Self.content(State(phase: .ringing, startedAt: Self.started)).caller, "Marie Tremblay")
    }

    /// No name anywhere is the "no caller ID" words, never an empty headline.
    func testNoNameAnywhereSaysNoCallerID() {
        let state = State(phase: .ringing, startedAt: Self.started, callerName: "")
        XCTAssertEqual(Self.content(state, attributesCaller: "   ").caller, "No caller ID")
        WidgetL10n.withLocale(.frCA) {
            XCTAssertEqual(Self.content(state, attributesCaller: "").caller, "Aucun afficheur")
        }
    }

    // MARK: - The status

    func testEachPhaseHasItsStatusAndGlyph() {
        let statuses: [DistrictCallActivityPhase: String] = [
            .ringing: "Incoming call",
            .aiAnswering: "The assistant is answering",
            .declined: "Declined. The assistant is taking a message.",
            .messageTaken: "Message taken",
            .transferred: "Transferred",
            .ended: "Call ended",
        ]
        let symbols: [DistrictCallActivityPhase: String] = [
            .ringing: "phone.arrow.down.left",
            .aiAnswering: "waveform",
            .declined: "text.bubble",
            .messageTaken: "text.bubble",
            .transferred: "arrow.triangle.branch",
            .ended: "phone.down",
        ]
        for phase in DistrictCallActivityPhase.allCases {
            let call = Self.content(State(phase: phase, startedAt: Self.started))
            XCTAssertEqual(call.status, statuses[phase], "\(phase)")
            XCTAssertEqual(call.symbol, symbols[phase], "\(phase)")
        }
    }

    func testTheStatusIsInCanadianFrench() {
        WidgetL10n.withLocale(.frCA) {
            XCTAssertEqual(Self.content(State(phase: .ringing, startedAt: Self.started)).status, "Appel entrant")
            XCTAssertEqual(Self.content(State(phase: .ended, startedAt: Self.started)).status, "Appel terminé")
        }
        // ⚠️ THE PIN ENDS WITH ITS BODY.
        XCTAssertEqual(Self.content(State(phase: .ringing, startedAt: Self.started)).status, "Incoming call")
    }

    // MARK: - The latest line

    func testTheLineIsClippedAndItsSpeakerNamed() {
        let state = State(
            phase: .aiAnswering,
            startedAt: Self.started,
            latestLine: "  My   water heater\nis leaking.  ",
            latestSpeaker: .caller
        )
        let call = Self.content(state)
        XCTAssertEqual(call.line, "My water heater is leaking.")
        XCTAssertEqual(call.speaker, "Caller")
        XCTAssertEqual(call.smallLine, "My water heater is leaking.")
        WidgetL10n.withLocale(.frCA) {
            XCTAssertEqual(Self.content(state).speaker, "Appelant")
            var assistant = state
            assistant.latestSpeaker = .assistant
            XCTAssertEqual(Self.content(assistant).speaker, "Assistante")
        }
    }

    /// A blank line is no line: the Smart Stack shows the status instead.
    func testABlankLineIsNoLineAndTheStatusTakesItsPlace() {
        let call = Self.content(State(phase: .ringing, startedAt: Self.started, latestLine: " \n "))
        XCTAssertNil(call.line)
        XCTAssertNil(call.speaker)
        XCTAssertEqual(call.smallLine, "Incoming call")
    }

    func testAnOverlongLineIsCutWithAnEllipsis() throws {
        let call = Self.content(State(
            phase: .aiAnswering,
            startedAt: Self.started,
            latestLine: String(repeating: "é", count: 500)
        ))
        let line = try XCTUnwrap(call.line)
        XCTAssertEqual(line.count, DistrictCallActivityLine.limit)
        XCTAssertTrue(line.hasSuffix("…"))
    }

    /// "Caller · line", the speaker strongly emphasized and the line plain.
    func testTheAttributedLineBoldsOnlyTheSpeaker() {
        let attributed = CallActivityContent.attributed(speaker: "Caller", line: "Hello")
        XCTAssertEqual(String(attributed.characters), "Caller · Hello")
        let runs = attributed.runs.map { (String(attributed[$0.range].characters), $0.inlinePresentationIntent) }
        XCTAssertEqual(runs.count, 2)
        XCTAssertEqual(runs.first?.0, "Caller")
        XCTAssertEqual(runs.first?.1, .stronglyEmphasized)
        XCTAssertNil(runs.last?.1)

        let plain = CallActivityContent.attributed(speaker: nil, line: "Hello")
        XCTAssertEqual(String(plain.characters), "Hello")
        XCTAssertTrue(plain.runs.allSatisfy { $0.inlinePresentationIntent == nil })
    }

    // MARK: - Stale

    func testStaleIsTheContexts() {
        XCTAssertTrue(Self.content(State(phase: .ringing, startedAt: Self.started), stale: true).stale)
        XCTAssertFalse(Self.content(State(phase: .ringing, startedAt: Self.started)).stale)
    }

    // MARK: - The clock

    func testARunningCallCountsUpFromItsStart() throws {
        let call = Self.content(State(phase: .aiAnswering, startedAt: Self.started))
        let start = try XCTUnwrap(DistrictCallActivityTime.date(Self.started))
        XCTAssertEqual(call.clock(compact: false), .running(since: start))
        XCTAssertEqual(call.clock(compact: true), .running(since: start))
    }

    /// An unreadable start shows no timer, rather than one counting from nowhere.
    func testAnUnreadableStartShowsNoTimer() {
        XCTAssertEqual(Self.content(State(phase: .ringing, startedAt: "yesterday")).clock(compact: false), .none)
        XCTAssertEqual(Self.content(State(phase: .ringing, startedAt: "")).clock(compact: true), .none)
    }

    /// ⛔ A START PAST `Date.distantFuture` WOULD BE AN EMPTY TIMER RANGE, WHICH TRAPS.
    func testAStartAfterTheDistantFutureShowsNoTimer() {
        let far = DistrictCallActivityTime.string(Date.distantFuture.addingTimeInterval(86400))
        let call = Self.content(State(phase: .aiAnswering, startedAt: far))
        XCTAssertNotNil(call.startedAt)
        XCTAssertEqual(call.clock(compact: false), .none)
        let edge = Self.content(State(
            phase: .aiAnswering,
            startedAt: DistrictCallActivityTime.string(Date.distantFuture)
        ))
        XCTAssertNotEqual(edge.clock(compact: false), .none)
    }

    /// An ended call shows its end time, never a timer, and nothing when the end is unknown.
    func testAnEndedCallShowsItsEndTime() throws {
        for phase in DistrictCallActivityPhase.allCases where phase.isOver {
            let call = Self.content(State(phase: phase, startedAt: Self.started))
            XCTAssertEqual(call.clock(compact: false), .none, "\(phase)")
        }
        let end = try Self.localDate(hour: 13, minute: 53)
        let call = Self.content(State(
            phase: .ended,
            startedAt: Self.started,
            endedAt: DistrictCallActivityTime.string(end)
        ))
        let english = Locale(identifier: "en_CA")
        XCTAssertEqual(
            call.clock(compact: false, locale: english),
            .ended(end.formatted(CallActivityContent.end(english)))
        )
        XCTAssertEqual(
            call.clock(compact: true, locale: english),
            .ended(end.formatted(CallActivityContent.compactEnd(english)))
        )
    }

    /// ⚠️ THE COMPACT ISLAND DROPS THE DAY PERIOD; the full time keeps it. In French the hour
    /// is the 24-hour clock either way.
    func testTheCompactEndTimeHasNoDayPeriod() throws {
        let end = try Self.localDate(hour: 13, minute: 53)
        let english = Locale(identifier: "en_CA")
        let full = end.formatted(CallActivityContent.end(english))
        let compact = end.formatted(CallActivityContent.compactEnd(english))
        XCTAssertTrue(full.lowercased().contains("p"), full)
        XCTAssertFalse(compact.lowercased().contains("p"), compact)
        XCTAssertTrue(compact.contains("53"), compact)

        let french = Locale(identifier: "fr_CA")
        let frenchCompact = end.formatted(CallActivityContent.compactEnd(french))
        XCTAssertTrue(frenchCompact.contains("13"), frenchCompact)
        XCTAssertTrue(frenchCompact.contains("53"), frenchCompact)
    }

    /// The clock's language is the widget's, unless a locale is given.
    func testTheClockFollowsTheWidgetsLanguage() throws {
        let end = try Self.localDate(hour: 13, minute: 53)
        let call = Self.content(State(
            phase: .ended,
            startedAt: Self.started,
            endedAt: DistrictCallActivityTime.string(end)
        ))
        WidgetL10n.withLocale(.frCA) {
            XCTAssertEqual(
                call.clock(compact: false),
                .ended(end.formatted(CallActivityContent.end(Locale(identifier: "fr_CA"))))
            )
        }
    }

    /// A content state sent with an end time it cannot read still draws, with no clock.
    func testAnUnreadableEndShowsNoClock() {
        let call = Self.content(State(phase: .transferred, startedAt: Self.started, endedAt: "soon"))
        XCTAssertNil(call.endedAt)
        XCTAssertEqual(call.clock(compact: true), .none)
        XCTAssertNotNil(Self.content(State(phase: .ended, startedAt: Self.started, endedAt: Self.ended)).endedAt)
    }

    // MARK: - Fixtures

    /// Today at `hour`:`minute` in this machine's zone, which is the zone the formats use.
    private static func localDate(hour: Int, minute: Int) throws -> Date {
        var components = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        components.hour = hour
        components.minute = minute
        return try XCTUnwrap(Calendar.current.date(from: components))
    }
}
