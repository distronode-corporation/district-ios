import Foundation

// What the two complications say and draw, and what their timeline reads, as plain values the
// watch tests can read (#154, #155). Compiled into the watch app and the complication
// extension like ``ComplicationState``; `ComplicationViews.swift` and the extension's provider
// only draw and hand these to WidgetKit.

// MARK: - Availability

extension ComplicationState {
    /// The availability complication's symbol: a question until the phone has said.
    var availabilitySymbol: String {
        guard signedIn, let available else { return "phone.badge.questionmark" }
        return available ? "phone.fill" : "phone.down.fill"
    }

    /// One word for the state, with no workspace.
    var availabilityWord: String {
        guard signedIn else { return WatchCopy.signedOut }
        guard let available else { return WatchCopy.openIphone }
        return available ? WatchCopy.available : WatchCopy.notAvailable
    }

    /// The rectangular family's one-line headline: ``availabilityWord``, except that the full
    /// "Open District AI on your iPhone" cannot fit one line there, so it takes the short form.
    var availabilityHeadline: String {
        guard signedIn else { return WatchCopy.signedOut }
        guard let available else { return WatchCopy.openIphoneShort }
        return available ? WatchCopy.available : WatchCopy.notAvailable
    }

    /// The inline family's line, and the circular family's spoken label: the state in the
    /// workspace when both are known, the one word otherwise.
    var availabilityInline: String {
        guard signedIn, let available, let workspaceName else { return availabilityWord }
        return available ? WatchCopy.availableIn(workspaceName) : WatchCopy.notAvailableIn(workspaceName)
    }

    /// The workspace under the rectangular family's headline. ⛔ None when signed out.
    var availabilitySubtitle: String? {
        signedIn ? workspaceName : nil
    }
}

// MARK: - Unread

extension ComplicationState {
    /// The count to draw, or nil when there is none to show (signed out, or unknown).
    var shownUnreadCount: Int? {
        guard signedIn else { return nil }
        return unreadCount
    }

    /// The inline family's line, and the spoken label of the other two.
    var unreadInline: String {
        guard signedIn else { return WatchCopy.signedOut }
        guard let unreadCount else { return WatchCopy.openIphoneShort }
        return WatchCopy.unreadMessages(unreadCount)
    }

    /// ⚠️ TWO DIGITS AT MOST: a circular complication has room for no more.
    static func unreadBadge(_ count: Int) -> String {
        count > 99 ? "99+" : String(count)
    }
}

// MARK: - The timeline

/// What a complication's timeline draws now, read from the App Group.
struct ComplicationReading: Equatable {
    let state: ComplicationState
    let relevance: ComplicationRelevance
}

extension ComplicationState {
    /// ⚠️ THE FACE EDITOR'S SAMPLE, SO IT IS MADE UP: never a real count or name.
    static let placeholder = ComplicationState(
        signedIn: true, workspaceName: "District", available: true, language: nil, unreadCount: 2
    )

    /// The state the watch app last wrote, for the complication of `kind` at `now`.
    ///
    /// ⚠️ IT SETS THE PHONE'S LANGUAGE, AS THE WATCH APP LAST HEARD IT (``WatchL10n/phoneLanguage``):
    /// the extension has no session of its own, and its words follow the phone's choice.
    /// Nothing stored, or nothing readable, is ``unknown``.
    static func reading(kind: String, from defaults: UserDefaults?, at now: Date) -> ComplicationReading {
        let state = load(from: defaults)
        WatchL10n.phoneLanguage = state.language
        return ComplicationReading(state: state, relevance: state.relevance(forKind: kind, at: now))
    }
}
