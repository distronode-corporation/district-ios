import Foundation

// What Recent calls, a call's detail, the Inbox and a thread decide, as plain values the watch
// tests can read (#154). The views in `Views/CallsView.swift` and `Views/InboxView.swift` only
// draw these.

/// One row of Recent calls.
enum CallsRow {
    /// "Completed · 5 min ago": the call log's outcome and the time against the watch's clock.
    static func detail(of call: WatchSnapshot.Call, relativeTime: String) -> String {
        "\(call.outcome) · \(relativeTime)"
    }

    /// Where a row leads: the call's card in the snapshot's workspace, or nil when the snapshot
    /// names none, and the row opens the snapshot's own fields (``CallDetailView``).
    static func destination(of call: WatchSnapshot.Call, workspaceId: String?) -> WatchDestination? {
        workspaceId.map { WatchDestination.callCard(workspaceId: $0, callId: call.id) }
    }
}

extension WatchSnapshot.Call {
    /// The detail screen's fields, in order. ⚠️ No duration row for a call that has none (a
    /// missed call), rather than an empty one.
    var detailFields: [WatchField] {
        var fields = [
            WatchField(label: WatchCopy.when, value: time),
            WatchField(label: WatchCopy.outcome, value: outcome),
        ]
        if let duration {
            fields.append(WatchField(label: WatchCopy.duration, value: duration))
        }
        return fields
    }
}

extension WatchSnapshot.Conversation {
    /// The unread dot's spoken label; an empty one for a read conversation, whose dot is clear.
    var unreadLabel: String {
        unread ? WatchCopy.unreadConversation : ""
    }
}

/// One conversation's screen: what it offers and what is disabled while a write is on its way.
///
/// ⛔ NO REPLY BOX WHEN THE SERVER OFFERS NO CHANNEL (``WatchSnapshot/Conversation/canReply``),
/// and no Mark read on a conversation already read.
struct ThreadScreen: Equatable {
    let conversation: WatchSnapshot.Conversation
    private let writes: [String: WatchWriteState]

    init(conversation: WatchSnapshot.Conversation, writes: [String: WatchWriteState]) {
        self.conversation = conversation
        self.writes = writes
    }

    var replyKey: String {
        WriteKey.reply(conversation.id)
    }

    var markReadKey: String {
        WriteKey.markRead(conversation.id)
    }

    var offersReply: Bool {
        conversation.canReply
    }

    var offersMarkRead: Bool {
        conversation.unread
    }

    /// ⛔ ONE REPLY AT A TIME: the box and the canned replies wait while one is on its way.
    var replyDisabled: Bool {
        writes[replyKey] == .sending
    }

    var markReadDisabled: Bool {
        writes[markReadKey] == .sending
    }

    /// The draft is cleared only once the phone says the reply was sent. ⚠️ A failed or
    /// unreachable reply keeps it, so the words are not lost.
    ///
    /// ⛔ AND ONLY WHEN WHAT WAS SENT WAS THE DRAFT (#194): a canned reply tapped after typing
    /// sends the canned words, and the typed ones stay in the box.
    static func clearsDraft(after state: WatchWriteState?, sent: String, draft: String) -> Bool {
        state == .succeeded(WatchCopy.replySent) && sent == draft
    }
}

/// The ready-made replies, in the watch's language.
enum CannedReply {
    static var all: [String] {
        [WatchCopy.cannedOnMyWay, WatchCopy.cannedCallBack, WatchCopy.cannedThanks, WatchCopy.cannedCantTalk]
    }
}
