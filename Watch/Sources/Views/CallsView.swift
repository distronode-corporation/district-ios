import SwiftUI

/// The last calls, newest first.
struct CallsView: View {
    let store: WatchStore
    /// nil when the phone could not read the call log, which is not an empty one.
    let calls: [WatchSnapshot.Call]?
    /// The snapshot's workspace: a row opens the call's card in it. nil opens the snapshot's
    /// own fields only.
    var workspaceId: String?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            List {
                switch WatchList(calls) {
                case .couldNotLoad:
                    Text(WatchCopy.couldNotLoad)
                        .font(.footnote)
                case .empty:
                    Text(WatchCopy.noCalls)
                        .foregroundStyle(.secondary)
                case let .items(calls):
                    ForEach(calls) { call in
                        if let destination = CallsRow.destination(of: call, workspaceId: workspaceId) {
                            NavigationLink(value: destination) {
                                row(call, at: context.date)
                            }
                        } else {
                            NavigationLink {
                                CallDetailView(store: store, call: call)
                            } label: {
                                row(call, at: context.date)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(WatchCopy.calls)
    }

    private func row(_ call: WatchSnapshot.Call, at date: Date) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(call.caller)
                .lineLimit(1)
            Text(CallsRow.detail(of: call, relativeTime: store.relativeTime(of: call, at: date)))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
    }
}

/// One call: who, when, and how it went, from the snapshot alone.
struct CallDetailView: View {
    let store: WatchStore
    let call: WatchSnapshot.Call

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(call.caller)
                    .font(.headline)
                Text(call.direction)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                ForEach(call.detailFields, id: \.self) { field in
                    WatchFieldView(field: field)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // ⚠️ A BARE ScrollView HAS NO SIDE MARGIN ON THE WATCH: the fields started at the
            // screen's edge, under the rounded corners, where the title and every list inset.
            .scenePadding(.horizontal)
        }
        .navigationTitle(WatchCopy.calls)
    }
}

/// A labelled value on a detail screen (``WatchField``).
struct WatchFieldView: View {
    let field: WatchField

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(field.label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(field.value)
                .font(.footnote)
        }
        .accessibilityElement(children: .combine)
    }
}
