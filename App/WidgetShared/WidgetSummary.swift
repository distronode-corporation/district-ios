import Foundation

/// What the Home Screen widget's timeline holds and how its figures read (#155).
///
/// ⚠️ SHARED BY THE APP AND THE WIDGET EXTENSION, like ``WidgetSnapshot``, so the app's tests
/// can reach it: an app-hosted unit test cannot load an extension's own code. The extension's
/// `SummaryProvider` and `SummaryView` only hand these to WidgetKit and draw them.
enum WidgetSummary {
    /// One moment of the widget: nil is the signed-out face.
    struct Moment: Equatable {
        let date: Date
        let snapshot: WidgetSnapshot?
    }

    /// The timeline from `now` for what the store read: what it shows now and, while the call
    /// count is fresh, the moment it turns into a dash (``WidgetSnapshot/timeline(from:)``).
    /// Nothing stored, or nothing readable, is one signed-out moment.
    static func timeline(for snapshot: WidgetSnapshot?, from now: Date) -> [Moment] {
        guard let snapshot else { return [Moment(date: now, snapshot: nil)] }
        return snapshot.timeline(from: now).map { Moment(date: $0.date, snapshot: $0.snapshot) }
    }

    /// The widget gallery's one moment: what the store read, as shown at `now`.
    static func moment(for snapshot: WidgetSnapshot?, at now: Date) -> Moment {
        Moment(date: now, snapshot: snapshot?.shown(at: now))
    }

    /// ⚠️ THE GALLERY'S SAMPLE, SO IT IS MADE UP: the product's name and zeros, never a real
    /// workspace or count.
    static func placeholder(at now: Date) -> Moment {
        Moment(
            date: now,
            snapshot: WidgetSnapshot(
                workspaceId: nil,
                workspaceName: "District AI",
                unreadMessages: 0,
                callsThisWeek: 0,
                callsReadAt: now,
                updatedAt: now
            )
        )
    }

    /// The workspace to name, or nil for the signed-out face: no snapshot, or one that names no
    /// workspace.
    static func workspaceName(of snapshot: WidgetSnapshot?) -> String? {
        snapshot?.workspaceName
    }

    /// A count as the widget writes it. ⚠️ A count the app has not read yet is a hyphen, never
    /// zero.
    static func figure(_ value: Int?, locale: Locale = WidgetL10n.locale) -> String {
        value.map { $0.formatted(.number.locale(locale)) } ?? "-"
    }
}
