import Foundation

// What the root, Home and the write rows decide, as plain values the watch tests can read
// (#154). The views in `Views/HomeView.swift` only draw these.
//
// ⚠️ PLAIN INPUTS, NO STORE: each takes the values its view reads from ``WatchStore``, so a
// test states a phase, a snapshot or a write and reads the answer without a phone.

/// A whole screen that says one thing: the symbol, an optional title and the sentence.
struct WatchNotice: Equatable {
    let symbol: String
    let title: String?
    let message: String
}

/// The root's choice: one sentence while there is nothing to show, or Home.
enum WatchRootScreen: Equatable {
    case notice(WatchNotice)
    case home(WatchSnapshot)

    init(phase: WatchPhase) {
        switch phase {
        case .waiting:
            self = .notice(WatchNotice(symbol: "iphone", title: nil, message: WatchCopy.waitingForIphone))
        case .versionMismatch:
            self = .notice(WatchNotice(
                symbol: "arrow.down.app",
                title: WatchCopy.updateIphone,
                message: WatchCopy.updateIphoneBody
            ))
        case .signedOut:
            self = .notice(WatchNotice(
                symbol: "person.crop.circle",
                title: WatchCopy.signInOnIphone,
                message: WatchCopy.signInBody
            ))
        case let .ready(snapshot):
            self = .home(snapshot)
        }
    }
}

/// Home's rows below the stale banner.
///
/// ⛔ NO LIVE ROW FROM A PHONE THAT DOES NOT KNOW THE REQUEST (``WatchLiveStore/liveSupported``),
/// whatever calls it last listed.
///
/// ⛔ NO LIVE ROW FROM ANOTHER WORKSPACE (#194). ``WatchLiveStore`` keeps the calls of the
/// workspace it last asked about until the next poll answers, so after a switch on the phone
/// Home would list the previous workspace's calls under the new one's name.
struct HomeScreen: Equatable {
    /// The unread row: the count, drawn in the accent colour when there is anything unread.
    struct Unread: Equatable {
        let count: Int
        let highlighted: Bool
    }

    /// nil when the snapshot names no workspace: Home then says so and shows nothing else.
    let workspaceName: String?
    let liveCalls: [WatchLiveCall]
    /// nil when the phone could not read it, which is not zero: no row at all.
    let unread: Unread?

    init(snapshot: WatchSnapshot, liveSupported: Bool, liveCalls: [WatchLiveCall]) {
        workspaceName = snapshot.workspace?.name
        let workspaceId = snapshot.workspace?.id
        self.liveCalls = liveSupported ? liveCalls.filter { $0.workspaceId == workspaceId } : []
        unread = snapshot.unreadCount.map { Unread(count: $0, highlighted: $0 > 0) }
    }
}

/// The "Available for calls" row.
///
/// ⛔ THE SWITCH SHOWS THE PHONE'S VALUE, NEVER THE ONE ASKED FOR, and it is disabled while a
/// write is on its way.
enum AvailabilityRowState: Equatable {
    /// The phone could not read it.
    case unreadable(String)
    /// A switch, naming its workspace under the title.
    case toggle(isOn: Bool, title: String, subtitle: String, disabled: Bool)
    /// The server gave a reason (a viewer, no member row): the state in words and the reason.
    case readOnly(text: String, note: String?)

    init(availability: WatchSnapshot.Availability?, workspaceName: String, write: WatchWriteState?) {
        guard let availability else {
            self = .unreadable(WatchCopy.availabilityUnreadable)
            return
        }
        guard availability.canToggle else {
            self = .readOnly(
                text: availability.available ? WatchCopy.available : WatchCopy.notAvailable,
                note: availability.note
            )
            return
        }
        self = .toggle(
            isOn: availability.available,
            title: WatchCopy.availableForCalls,
            subtitle: WatchCopy.callsIn(workspaceName),
            disabled: write == .sending
        )
    }

    /// The write's own row goes under a switch or a reason, never under "could not read".
    var showsWriteStatus: Bool {
        if case .unreadable = self {
            return false
        }
        return true
    }
}

/// What a write's row under its control shows.
///
/// ⛔ "iPhone NOT REACHABLE" IS A FAILURE, said with its own title and reason, never a quiet
/// row: a reply that never left the wrist must not read as sent.
enum WriteStatusDisplay: Equatable {
    case hidden
    case sending
    case succeeded(String)
    case failed(title: String, reason: String)

    init(_ state: WatchWriteState?) {
        switch state {
        case .none:
            self = .hidden
        case .sending:
            self = .sending
        case let .succeeded(message):
            self = .succeeded(message)
        case let .failed(title, reason):
            self = .failed(title: title, reason: reason)
        case .unreachable:
            self = .failed(title: WatchCopy.iphoneNotReachable, reason: WatchCopy.iphoneNotReachableBody)
        }
    }
}

/// A labelled value on a detail screen: "When", "Outcome", "Duration", "Summary".
struct WatchField: Equatable, Hashable {
    let label: String
    let value: String
}

/// A list the phone may not have been able to read.
///
/// ⛔ nil IS NOT EMPTY: a list the phone could not read says so, and an empty one says there
/// is nothing in it.
enum WatchList<Item: Equatable>: Equatable {
    case couldNotLoad
    case empty
    case items([Item])

    init(_ items: [Item]?) {
        guard let items else {
            self = .couldNotLoad
            return
        }
        self = items.isEmpty ? .empty : .items(items)
    }
}
