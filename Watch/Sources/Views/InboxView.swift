import SwiftUI

/// The latest conversations, unread first to the eye.
struct InboxView: View {
    let store: WatchStore
    /// nil when the phone could not read the inbox, which is not an empty one.
    let conversations: [WatchSnapshot.Conversation]?

    var body: some View {
        List {
            switch WatchList(conversations) {
            case .couldNotLoad:
                Text(WatchCopy.couldNotLoad)
                    .font(.footnote)
            case .empty:
                Text(WatchCopy.noConversations)
                    .foregroundStyle(.secondary)
            case let .items(conversations):
                ForEach(conversations) { conversation in
                    NavigationLink(value: WatchDestination.thread(conversation)) {
                        ConversationRow(conversation: conversation)
                    }
                }
            }
        }
        .navigationTitle(WatchCopy.inbox)
    }
}

struct ConversationRow: View {
    let conversation: WatchSnapshot.Conversation

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Circle()
                .fill(conversation.unread ? Color.accentColor : .clear)
                .frame(width: 7, height: 7)
                .accessibilityLabel(conversation.unreadLabel)
            VStack(alignment: .leading, spacing: 2) {
                Text(conversation.title)
                    .font(conversation.unread ? .body.weight(.semibold) : .body)
                    .lineLimit(1)
                Text(conversation.preview)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
    }
}

/// One conversation's latest message, with Reply and Mark read.
///
/// ⚠️ THE PREVIEW ONLY. The watch holds what the snapshot carried, which is the latest
/// message's first line; the whole thread is on the phone.
struct ThreadView: View {
    let store: WatchStore
    let conversation: WatchSnapshot.Conversation

    @State private var draft = ""

    private var screen: ThreadScreen {
        ThreadScreen(conversation: conversation, writes: store.writes)
    }

    var body: some View {
        List {
            Section {
                Text(conversation.preview)
                    .font(.footnote)
            } header: {
                Text(conversation.title)
            }
            if screen.offersReply {
                replySection
            } else {
                Text(WatchCopy.cannotReply)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if screen.offersMarkRead {
                Section {
                    Button(WatchCopy.markRead) {
                        Task { await store.markRead(conversation) }
                    }
                    .disabled(screen.markReadDisabled)
                    .accessibilityIdentifier("watch.thread.markRead")
                    WriteStatusRow(store: store, key: screen.markReadKey)
                }
            }
        }
        .navigationTitle(WatchCopy.inbox)
    }

    private var replySection: some View {
        Section {
            WriteStatusRow(store: store, key: screen.replyKey)
            // ⚠️ THE SYSTEM'S OWN INPUT: dictation, Scribble or the keyboard.
            TextField(WatchCopy.dictateReply, text: $draft)
                .onSubmit { send(draft) }
                .disabled(screen.replyDisabled)
                .accessibilityIdentifier("watch.thread.compose")
            ForEach(CannedReply.all, id: \.self) { text in
                Button(text) { send(text) }
                    .disabled(screen.replyDisabled)
            }
        } header: {
            Text(WatchCopy.reply)
        }
    }

    private func send(_ text: String) {
        Task {
            await store.reply(text, to: conversation)
            if ThreadScreen.clearsDraft(after: store.writes[screen.replyKey], sent: text, draft: draft) {
                draft = ""
            }
        }
    }
}
