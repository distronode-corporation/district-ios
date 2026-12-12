import Foundation

// What a call in progress and a call's card decide, as plain values the watch tests can read
// (#154). The views in `Views/LiveViews.swift` only draw these.

/// A call in progress: its status line, what is said about the transcript, and whether the
/// steering is offered.
struct LiveCallScreen: Equatable {
    let call: WatchLiveCall
    /// The transcript of THIS call, or nil. ⚠️ The store holds one transcript, and a screen
    /// left behind for another call must not draw that call's lines.
    let transcript: WatchLiveTranscript?
    private let writes: [String: WatchWriteState]

    init(call: WatchLiveCall, transcript: WatchLiveTranscript?, writes: [String: WatchWriteState]) {
        self.call = call
        self.transcript = transcript?.call.id == call.id ? transcript : nil
        self.writes = writes
    }

    /// Before the first word from the phone, the call is connecting.
    var phase: WatchLivePhase {
        transcript?.phase ?? .connecting
    }

    var statusText: String {
        switch phase {
        case .connecting: WatchCopy.liveConnecting
        case .live: WatchCopy.liveNow
        case .ended: WatchCopy.liveEnded
        case .unavailable: WatchCopy.liveUnavailable
        }
    }

    /// The status is drawn as live, with the waveform and the accent colour, only while it is.
    var isLive: Bool {
        phase == .live
    }

    var statusSymbol: String {
        isLive ? "waveform" : "phone"
    }

    /// ⛔ SAID, NOT IMPLIED: a transcript that stopped moving would read as silence.
    var failure: String? {
        transcript?.failure
    }

    /// The sentence under the failure, for the one failure that has one.
    var failureDetail: String? {
        failure == WatchCopy.iphoneNotReachable ? WatchCopy.iphoneNotReachableBody : nil
    }

    /// Lines were missed (the phone joined late, or dropped some): said under the status.
    var showsIncomplete: Bool {
        transcript?.complete == false
    }

    /// "Waiting for the first words": a transcript with nothing in it yet, on a call that has
    /// one to give.
    var showsWaiting: Bool {
        guard let transcript else { return false }
        return transcript.lines.isEmpty && transcript.interim == nil && transcript.phase != .unavailable
    }

    /// ⛔ NO STEERING FOR A VIEWER, AND NONE ONCE THE CALL HAS ENDED: the buttons are not
    /// drawn, rather than drawn and refused.
    var offersSteering: Bool {
        call.canWhisper && transcript?.phase != .ended
    }

    var whisperKey: String {
        WriteKey.whisper(call.id)
    }

    /// ⛔ ONE NOTE AT A TIME: the steering waits while one is on its way.
    var steeringDisabled: Bool {
        writes[whisperKey] == .sending
    }

    var receipt: WatchWhisperReceipt? {
        transcript?.receipt
    }
}

extension WatchWhisperReceipt {
    var symbol: String {
        applied ? "checkmark.circle" : "exclamationmark.circle"
    }

    /// What VoiceOver says when the receipt arrives: the headline, then the detail when there
    /// is one.
    var announcement: String {
        [headline, detail].compactMap(\.self).joined(separator: " ")
    }
}

/// One call's card: the header from the card or, until it arrives, the snapshot's row, the
/// summary's state, and whether "Call back" is offered.
///
/// ⚠️ THE SNAPSHOT'S ROW FIRST, WHEN THERE IS ONE, so Recent calls opens on something at once
/// and a phone too old to answer the card still shows what the list already knew.
struct CallCardScreen: Equatable {
    /// Where the summary stands.
    enum Summary: Equatable {
        case loading
        case text(String)
        /// The summary is still being written and the phone is still asking for it.
        case pending
        /// No summary, and the phone's reason or the generic sentence.
        case note(String)
        /// The card could not be read. `emphasized` when there is no row from the snapshot
        /// either, so the failure is all the screen has.
        case failed(String, emphasized: Bool)
    }

    let card: WatchCallCard?
    let caller: String?
    let direction: String?
    let fields: [WatchField]
    let summary: Summary

    init(state: WatchCardState?, seed: WatchSnapshot.Call?) {
        var card: WatchCallCard?
        switch state {
        case .none, .loading:
            summary = .loading
        case let .card(loaded, asking):
            card = loaded
            if let text = loaded.summary {
                summary = .text(text)
            } else if loaded.summaryPending, asking {
                summary = .pending
            } else {
                summary = .note(loaded.summaryNote ?? WatchCopy.noSummary)
            }
        case let .failed(reason):
            summary = .failed(reason, emphasized: seed == nil)
        }
        self.card = card
        caller = card?.caller ?? seed?.caller
        direction = seed?.direction
        var fields: [WatchField] = []
        if let time = card?.time ?? seed?.time {
            fields.append(WatchField(label: WatchCopy.when, value: time))
        }
        if let outcome = card?.outcome ?? seed?.outcome {
            fields.append(WatchField(label: WatchCopy.outcome, value: outcome))
        }
        if let duration = seed?.duration {
            fields.append(WatchField(label: WatchCopy.duration, value: duration))
        }
        self.fields = fields
    }

    /// The card's next steps, one bullet each; none before the card arrives.
    var actionItems: [String] {
        (card?.actionItems ?? []).map { "• \($0)" }
    }

    /// ⛔ ONLY WHEN THE CARD SAYS SO: a handoff to the phone, never a call from the wrist.
    var offersCallBack: Bool {
        card?.canCallBack == true
    }
}

extension MessageLongLook {
    /// The long look's headline: the sender's name, or the alert's title when the extension
    /// could not name one.
    var heading: String {
        sender ?? title
    }
}
