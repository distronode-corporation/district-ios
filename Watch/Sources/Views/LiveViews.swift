import SwiftUI

/// A call in progress: its transcript as it is spoken, and the lines that steer the assistant.
///
/// ⛔ THE TRANSCRIPT IS HELD WHILE THIS SCREEN IS, AND NO LONGER: ``WatchLiveStore/open(_:)`` on
/// appear, ``WatchLiveStore/close()`` on disappear, which also tells the phone to stop.
///
/// ⛔ NO STEERING FOR A VIEWER (``WatchLiveCall/canWhisper``): the buttons are not drawn, rather
/// than drawn and refused.
struct LiveCallView: View {
    let store: WatchStore
    let call: WatchLiveCall
    @State private var draft = ""

    private static let bottom = "watch.live.bottom"
    private static let receipt = "watch.live.receipt"

    private var screen: LiveCallScreen {
        LiveCallScreen(call: call, transcript: store.live.transcript, writes: store.writes)
    }

    private var transcript: WatchLiveTranscript? {
        screen.transcript
    }

    var body: some View {
        ScrollViewReader { proxy in
            List {
                Section {
                    status
                    lines
                    Color.clear
                        .frame(height: 1)
                        .listRowBackground(Color.clear)
                        .id(Self.bottom)
                }
                if screen.offersSteering {
                    steering
                }
            }
            // ⚠️ THE NEWEST LINE STAYS IN VIEW: a wrist glances, it does not scroll to find it.
            .onChange(of: transcript?.lines.count) { proxy.scrollTo(Self.bottom, anchor: .bottom) }
            .onChange(of: transcript?.interim?.text) { proxy.scrollTo(Self.bottom, anchor: .bottom) }
            // ⚠️ A RECEIPT THAT ARRIVES IS BROUGHT INTO VIEW: it answers the note just sent from this
            // wrist, which is what the person is waiting to read (Q4).
            .onChange(of: transcript?.receipt, initial: true) { _, receipt in
                guard let receipt else { return }
                proxy.scrollTo(Self.receipt, anchor: .bottom)
                // ⛔ AND SAID ALOUD (xhigh review of PR #101, item 11).
                AccessibilityNotification.Announcement(receipt.announcement).post()
            }
        }
        .navigationTitle(call.caller)
        .onAppear { store.live.open(call) }
        .onDisappear { store.live.close() }
    }

    @ViewBuilder
    private var status: some View {
        Label(screen.statusText, systemImage: screen.statusSymbol)
            .font(.footnote)
            .foregroundStyle(screen.isLive ? Color.accentColor : .secondary)
        if let failure = screen.failure {
            // ⛔ SAID, NOT IMPLIED: a transcript that stopped moving would read as silence.
            VStack(alignment: .leading, spacing: 2) {
                Label(failure, systemImage: "exclamationmark.triangle")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.red)
                if let detail = screen.failureDetail {
                    Text(detail)
                        .font(.caption2)
                }
            }
            .accessibilityIdentifier("watch.live.failure")
        }
        if screen.showsIncomplete {
            Text(WatchCopy.liveIncomplete)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var lines: some View {
        if let transcript {
            if screen.showsWaiting {
                Text(WatchCopy.liveWaiting)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            ForEach(transcript.lines) { line in
                LiveLineRow(line: line, provisional: false)
            }
            if let interim = transcript.interim {
                LiveLineRow(line: interim, provisional: true)
            }
        }
    }

    private var steering: some View {
        let screen = screen
        let sending = screen.steeringDisabled
        return Section(WatchCopy.steerHeader) {
            // ⚠️ DOUBLE TAP SENDS THE FIRST LINE (watchOS 11): the one a hand that is busy
            // reaches for, and a gesture that cannot be aimed has to mean one thing.
            Button(WatchCopy.whisperCallBackToday) { send(WatchCopy.whisperCallBackToday) }
                .disabled(sending)
                .primaryActionShortcut()
            Button(WatchCopy.whisperAskWhatAbout) { send(WatchCopy.whisperAskWhatAbout) }
                .disabled(sending)
            // ⚠️ DICTATION OR SCRIBBLE: the system's text input on the watch offers both.
            TextField(WatchCopy.whisperOther, text: $draft)
                .onSubmit {
                    send(draft)
                    draft = ""
                }
                .disabled(sending)
            WriteStatusRow(store: store, key: screen.whisperKey)
            if let receipt = screen.receipt {
                ReceiptRow(receipt: receipt)
                    .id(Self.receipt)
            }
        }
        .accessibilityIdentifier("watch.live.steer")
    }

    private func send(_ text: String) {
        Task { await store.whisper(text, on: call) }
    }
}

/// The receptionist's answer to the latest note: used, or not used and why (decided
/// 2026-11-05). ⚠️ The words are the phone's, already in its language (``WatchWhisperReceipt``).
struct ReceiptRow: View {
    let receipt: WatchWhisperReceipt

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(receipt.headline, systemImage: receipt.symbol)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(receipt.applied ? Color.accentColor : .orange)
            if let detail = receipt.detail {
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("watch.live.receipt")
    }
}

/// One line of the transcript: who, then what.
struct LiveLineRow: View {
    let line: WatchLiveLine
    /// An interim line, still being heard: drawn lighter, and replaced as it settles.
    let provisional: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(line.speaker)
                .font(.caption2)
                .foregroundStyle(line.fromCaller ? Color.secondary : Color.accentColor)
            Text(line.text)
                .font(.footnote)
                .foregroundStyle(provisional ? Color.secondary : Color.primary)
                .italic(provisional)
        }
        .accessibilityElement(children: .combine)
    }
}

/// One call's card: who, how it went, the summary and what to do next, and "Call back".
///
/// ⚠️ THE SNAPSHOT'S ROW FIRST, WHEN THERE IS ONE, so Recent calls opens on something at once
/// and a phone too old to answer the card (``WatchCardState/failed(_:)``) still shows what the
/// list already knew.
///
/// ⛔ "CALL BACK" IS A HANDOFF, NOT A CALL: the watch places nothing, and the activity carries
/// the call id (``CallBackHandoff``), never the number. The phone looks the number up and only
/// fills its dialler.
struct CallCardView: View {
    let store: WatchStore
    let workspaceId: String
    let callId: String
    let seed: WatchSnapshot.Call?
    @State private var handingOff = false

    private var screen: CallCardScreen {
        CallCardScreen(state: store.live.cards[callId], seed: seed)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                header
                summary
                callBack
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .scenePadding(.horizontal)
        }
        .navigationTitle(WatchCopy.callTitle)
        .task(id: callId) { await store.live.loadCard(workspaceId: workspaceId, callId: callId) }
        .userActivity(CallBackHandoff.activityType, isActive: handingOff) { activity in
            activity.isEligibleForHandoff = true
            activity.addUserInfoEntries(from: CallBackHandoff.userInfo(workspaceId: workspaceId, callId: callId))
        }
    }

    @ViewBuilder
    private var header: some View {
        let screen = screen
        if let caller = screen.caller {
            Text(caller)
                .font(.headline)
        }
        if let direction = screen.direction {
            Text(direction)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        ForEach(screen.fields, id: \.self) { field in
            WatchFieldView(field: field)
        }
    }

    @ViewBuilder
    private var summary: some View {
        let screen = screen
        switch screen.summary {
        case .loading:
            ProgressView()
        case let .text(summary):
            WatchFieldView(field: WatchField(label: WatchCopy.summary, value: summary))
        case .pending:
            HStack {
                ProgressView()
                    .frame(width: 20)
                Text(WatchCopy.summaryOnItsWay)
                    .font(.footnote)
            }
            .accessibilityIdentifier("watch.card.pending")
        case let .note(note):
            Text(note)
                .font(.footnote)
                .foregroundStyle(.secondary)
        case let .failed(reason, emphasized):
            Label(reason, systemImage: "exclamationmark.triangle")
                .font(.footnote)
                .foregroundStyle(emphasized ? Color.red : Color.secondary)
        }
        if !screen.actionItems.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text(WatchCopy.actionItems)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                ForEach(screen.actionItems, id: \.self) { item in
                    Text(item)
                        .font(.footnote)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder
    private var callBack: some View {
        if screen.offersCallBack {
            Button(WatchCopy.callBack) { handingOff = true }
                .accessibilityIdentifier("watch.card.call-back")
                .primaryActionShortcut()
            if handingOff {
                Text(WatchCopy.callBackHint)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

extension View {
    /// Double Tap presses this control: `handGestureShortcut(.primaryAction)`.
    ///
    /// ⚠️ watchOS 11 AND LATER; THE FLOOR IS 10, where this draws the control unchanged. ⛔ ONE
    /// PER SCREEN: the system picks one primary action, and two would make it a guess.
    @ViewBuilder
    func primaryActionShortcut() -> some View {
        if #available(watchOS 11, *) {
            handGestureShortcut(.primaryAction)
        } else {
            self
        }
    }
}
