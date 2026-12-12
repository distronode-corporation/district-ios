import Foundation

/// What every view of the call's Live Activity reads, decided once from its attributes and
/// state (#155).
///
/// ⚠️ SHARED BY THE APP AND THE WIDGET EXTENSION, like ``DistrictCallActivityAttributes``, so
/// the app's tests can reach it: an app-hosted unit test cannot load an extension's own code.
/// The extension builds this from its `ActivityViewContext` and only draws it.
///
/// ⛔ NOTHING HERE IS LOGGED: a caller's name and a line of the conversation (decided
/// 2026-10-25).
struct CallActivityContent: Equatable {
    let phase: DistrictCallActivityPhase
    let caller: String
    let startedAt: Date?
    let endedAt: Date?
    let line: String?
    let speaker: String?
    let stale: Bool

    init(
        attributes: DistrictCallActivityAttributes,
        state: DistrictCallActivityAttributes.ContentState,
        stale: Bool
    ) {
        phase = state.phase
        // ⚠️ A NAME THE STATE CARRIES WINS: it was resolved after the start.
        let name = [state.callerName, attributes.callerName]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }
        caller = name ?? WidgetCopy.noCallerId
        startedAt = DistrictCallActivityTime.date(state.startedAt)
        endedAt = DistrictCallActivityTime.date(state.endedAt)
        line = state.latestLine.flatMap(DistrictCallActivityLine.clip)
        speaker = switch state.latestSpeaker {
        case .caller: WidgetCopy.speakerCaller
        case .assistant: WidgetCopy.speakerAssistant
        case nil: nil
        }
        self.stale = stale
    }

    var status: String {
        switch phase {
        case .ringing: WidgetCopy.phaseRinging
        case .aiAnswering: WidgetCopy.phaseAiAnswering
        case .declined: WidgetCopy.phaseDeclined
        case .messageTaken: WidgetCopy.phaseMessageTaken
        case .transferred: WidgetCopy.phaseTransferred
        case .ended: WidgetCopy.phaseEnded
        }
    }

    /// The Apple Watch Smart Stack's second line: the latest line, or the status before there
    /// is one.
    var smallLine: String {
        line ?? status
    }

    /// One symbol per phase, so the Dynamic Island's smallest forms still say something.
    var symbol: String {
        switch phase {
        case .ringing: "phone.arrow.down.left"
        case .aiAnswering: "waveform"
        case .declined, .messageTaken: "text.bubble"
        case .transferred: "arrow.triangle.branch"
        case .ended: "phone.down"
        }
    }

    /// "Caller · line", the speaker in bold. ⚠️ Plain strings, never a localization key: the
    /// line is the caller's own words.
    static func attributed(speaker: String?, line: String) -> AttributedString {
        guard let speaker else { return AttributedString(line) }
        var head = AttributedString(speaker)
        head.inlinePresentationIntent = .stronglyEmphasized
        return head + AttributedString(" · " + line)
    }

    /// What the clock shows.
    enum Clock: Equatable {
        /// Nothing: an ended call with no end time, or a running one with no start.
        case none
        /// A timer counting up from the start.
        case running(since: Date)
        /// The end time, already formatted.
        case ended(String)
    }

    /// The time on the call: counting up while it goes, the end time once over.
    ///
    /// ⚠️ In compact the end time drops its day period (`12:53`, `13 h 19`): the Lock Screen and
    /// the expanded island beside it carry the full time. ⛔ NO TIMER FROM A START AFTER
    /// `Date.distantFuture`: the timer's range would be empty, and an empty closed range traps,
    /// which would take the extension down on one bad push.
    func clock(compact: Bool, locale: Locale = WidgetL10n.locale) -> Clock {
        if phase.isOver {
            guard let endedAt else { return .none }
            return .ended(endedAt.formatted(compact ? Self.compactEnd(locale) : Self.end(locale)))
        }
        guard let startedAt, startedAt <= Date.distantFuture else { return .none }
        return .running(since: startedAt)
    }

    /// The end time with its day period: `12:53 p.m.` / `13 h 53`.
    static func end(_ locale: Locale) -> Date.FormatStyle {
        Date.FormatStyle(date: .omitted, time: .shortened, locale: locale)
    }

    /// Hour and minute, no day period: `12:53` / `13 h 19`.
    static func compactEnd(_ locale: Locale) -> Date.FormatStyle {
        Date.FormatStyle(locale: locale).hour(.defaultDigits(amPM: .omitted)).minute()
    }
}
