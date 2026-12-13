import SwiftUI

/// The root: chooses between waiting, update, signed out and the signed-in home.
struct WatchRootView: View {
    let store: WatchStore

    var body: some View {
        switch WatchRootScreen(phase: store.phase) {
        case let .notice(notice):
            MessageScreen(symbol: notice.symbol, title: notice.title, message: notice.message)
        case let .home(snapshot):
            // ⚠️ THE PATH IS THE STORE'S, so a tapped notification can open a thread.
            NavigationStack(path: Binding(get: { store.path }, set: { store.path = $0 })) {
                HomeView(store: store, snapshot: snapshot)
                    .watchDestinations(store: store, snapshot: snapshot)
            }
        }
    }
}

/// Workspace, availability, unread, and the way into Calls and Inbox. ⚠️ What it shows is
/// decided by ``HomeScreen``, where the watch tests read it; this only draws it.
struct HomeView: View {
    let store: WatchStore
    let snapshot: WatchSnapshot

    private var screen: HomeScreen {
        HomeScreen(snapshot: snapshot, liveSupported: store.live.liveSupported, liveCalls: store.live.calls)
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            List {
                if let banner = store.staleBanner(at: context.date) {
                    StaleBanner(text: banner)
                }
                if let workspaceName = screen.workspaceName {
                    Section {
                        AvailabilityRow(
                            store: store,
                            workspaceName: workspaceName,
                            availability: snapshot.availability
                        )
                    } header: {
                        Text(workspaceName)
                            .accessibilityAddTraits(.isHeader)
                    }
                    Section {
                        liveRows
                        unreadRow
                        NavigationLink(value: WatchDestination.calls) {
                            Label(WatchCopy.calls, systemImage: "phone")
                        }
                        .accessibilityIdentifier("watch.home.calls")
                        NavigationLink(value: WatchDestination.inbox) {
                            Label(WatchCopy.inbox, systemImage: "tray")
                        }
                        .accessibilityIdentifier("watch.home.inbox")
                    }
                } else {
                    Text(WatchCopy.noWorkspace)
                        .font(.footnote)
                }
            }
            .navigationTitle("District AI")
        }
        // ⚠️ ASKED WHILE HOME IS SHOWN, and not otherwise: the list is a read on the phone.
        .task(id: snapshot.workspace?.id) {
            guard let workspaceId = snapshot.workspace?.id else { return }
            await store.live.pollCalls(workspaceId: workspaceId)
        }
    }

    /// A row per call in progress. ⛔ NONE FROM A PHONE THAT DOES NOT KNOW THE REQUEST
    /// (``HomeScreen/liveCalls``).
    private var liveRows: some View {
        ForEach(screen.liveCalls) { call in
            NavigationLink(value: WatchDestination.live(call)) {
                VStack(alignment: .leading, spacing: 2) {
                    Label(WatchCopy.liveCall, systemImage: "waveform")
                        .foregroundStyle(Color.accentColor)
                    Text(call.caller)
                        .font(.caption2)
                        .lineLimit(1)
                }
            }
            .accessibilityIdentifier("watch.home.live")
        }
    }

    @ViewBuilder
    private var unreadRow: some View {
        if let unread = screen.unread {
            LabeledContent(WatchCopy.unread) {
                Text(unread.count, format: .number)
                    .font(.headline)
                    .foregroundStyle(unread.highlighted ? Color.accentColor : .secondary)
            }
        }
    }
}

extension View {
    /// The screens of ``WatchDestination``, drawn from the snapshot shown now.
    ///
    /// ⛔ ONE REGISTRATION PER STACK, at its root: a second one for the same type further up
    /// the stack is ambiguous to SwiftUI.
    func watchDestinations(store: WatchStore, snapshot: WatchSnapshot) -> some View {
        navigationDestination(for: WatchDestination.self) { destination in
            switch destination {
            case .calls:
                CallsView(store: store, calls: snapshot.calls, workspaceId: snapshot.workspace?.id)
            case .inbox:
                InboxView(store: store, conversations: snapshot.conversations)
            case let .thread(conversation):
                ThreadView(store: store, conversation: conversation)
            case let .live(call):
                LiveCallView(store: store, call: call)
            case let .callCard(workspaceId, callId):
                CallCardView(
                    store: store,
                    workspaceId: workspaceId,
                    callId: callId,
                    seed: snapshot.calls?.first { $0.id == callId }
                )
            }
        }
    }
}

/// The "Available for calls" switch, naming its workspace.
///
/// ⛔ THE SWITCH SHOWS THE PHONE'S VALUE, NEVER THE ONE ASKED FOR. A write goes to the
/// phone; the switch moves when the next snapshot says the server wrote it.
struct AvailabilityRow: View {
    let store: WatchStore
    let workspaceName: String
    let availability: WatchSnapshot.Availability?

    var body: some View {
        let key = availability.map { WriteKey.availability($0.workspaceId) }
        let row = AvailabilityRowState(
            availability: availability,
            workspaceName: workspaceName,
            write: key.flatMap { store.writes[$0] }
        )
        switch row {
        case let .unreadable(text):
            Text(text)
                .font(.footnote)
                .foregroundStyle(.secondary)
        case let .toggle(isOn, title, subtitle, disabled):
            Toggle(isOn: Binding(
                get: { isOn },
                set: { value in Task { await store.setAvailable(value) } }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .disabled(disabled)
            .accessibilityIdentifier("watch.home.availability")
        case let .readOnly(text, note):
            VStack(alignment: .leading, spacing: 2) {
                Text(text)
                if let note {
                    Text(note)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        // `key` is nil only with no availability, which is the unreadable row and shows no status.
        if row.showsWriteStatus, let key {
            WriteStatusRow(store: store, key: key)
        }
    }
}

/// "Updated 20 min ago".
struct StaleBanner: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "clock.arrow.circlepath")
            .font(.footnote)
            .foregroundStyle(.orange)
            .accessibilityIdentifier("watch.stale")
    }
}

/// A whole screen that says one thing.
struct MessageScreen: View {
    let symbol: String
    let title: String?
    let message: String

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
                    .accessibilityHidden(true)
                if let title {
                    Text(title)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                }
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 4)
        }
    }
}

/// The state of one write, under the control that started it.
struct WriteStatusRow: View {
    let store: WatchStore
    let key: String

    var body: some View {
        switch WriteStatusDisplay(store.writes[key]) {
        case .hidden:
            EmptyView()
        case .sending:
            HStack {
                ProgressView()
                    .frame(width: 20)
                Text(WatchCopy.sending)
                    .font(.footnote)
            }
        case let .succeeded(message):
            Label(message, systemImage: "checkmark.circle")
                .font(.footnote)
                .foregroundStyle(.green)
        case let .failed(title, reason):
            failure(title: title, reason: reason)
        }
    }

    private func failure(title: String, reason: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: "exclamationmark.triangle")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.red)
            Text(reason)
                .font(.caption2)
            Button(WatchCopy.tryAgain) { store.dismissWrite(key) }
                .font(.footnote)
        }
        .accessibilityIdentifier("watch.write.failure")
    }
}
