#if DEBUG

    import SwiftUI
    import WidgetKit

    /// Debug-only screens with made-up data, for screenshots of states a simulator cannot
    /// reach without a signed-in phone.
    ///
    /// ⛔ COMPILED OUT OF RELEASE, LIKE THE iPHONE'S `UITestSession`: the whole file is inside
    /// `#if DEBUG`, so no archive carries it. Armed only by launch arguments:
    ///
    ///     -WatchPreview demo|signedOut|update   which state to show (nothing is sent or kept)
    ///     -WatchPreviewScreen home|calls|call|inbox|thread|live|card|complication|unreadComplication
    ///     -WatchPreviewLanguage en|fr-CA        the phone's language in the made-up snapshot
    ///     -WatchPreviewStale                    a snapshot 25 minutes old
    ///     -WatchPreviewWrite unreachable|failed the thread's reply state
    ///     -WatchPreviewReceipt used|notUsed|noAnswer the live call's whisper receipt
    ///
    /// ⚠️ THE WATCH CONNECTIVITY SESSION IS NOT STARTED WHILE ARMED, so a real snapshot cannot
    /// replace the made-up one mid-screenshot.
    enum WatchPreviewSeam {
        @MainActor @ViewBuilder
        static func view(for screen: String, store: WatchStore) -> some View {
            if let snapshot = store.snapshot {
                switch screen {
                case "calls":
                    NavigationStack {
                        CallsView(store: store, calls: snapshot.calls, workspaceId: snapshot.workspace?.id)
                            .watchDestinations(store: store, snapshot: snapshot)
                    }
                case "live":
                    NavigationStack {
                        if let call = store.live.calls.first {
                            LiveCallView(store: store, call: call)
                        }
                    }
                case "card":
                    NavigationStack {
                        CallCardView(store: store, workspaceId: "ws_demo", callId: "c1", seed: snapshot.calls?.first)
                    }
                case "call":
                    NavigationStack {
                        if let call = snapshot.calls?.first {
                            CallDetailView(store: store, call: call)
                        }
                    }
                case "inbox":
                    NavigationStack {
                        InboxView(store: store, conversations: snapshot.conversations)
                            .watchDestinations(store: store, snapshot: snapshot)
                    }
                case "thread":
                    NavigationStack {
                        if let conversation = snapshot.conversations?.first {
                            ThreadView(store: store, conversation: conversation)
                        }
                    }
                case "complication":
                    complications(ComplicationState(snapshot))
                case "unreadComplication":
                    unreadComplications(ComplicationState(snapshot))
                default:
                    WatchRootView(store: store)
                }
            } else if screen == "complication" {
                complications(ComplicationState(signedIn: false, workspaceName: nil, available: nil, language: nil))
            } else if screen == "unreadComplication" {
                unreadComplications(.unknown)
            } else {
                WatchRootView(store: store)
            }
        }

        /// The three families on one screen, roughly at their sizes on a face.
        @MainActor
        private static func complications(_ state: ComplicationState) -> some View {
            VStack(spacing: 10) {
                ComplicationView(state: state, family: .accessoryCircular)
                    .frame(width: 50, height: 50)
                ComplicationView(state: state, family: .accessoryRectangular)
                    .frame(height: 50)
                    .padding(.horizontal, 8)
                ComplicationView(state: state, family: .accessoryInline)
                    .font(.footnote)
            }
        }

        /// The unread complication's three families, likewise. ⚠️ The count is
        /// `.privacySensitive()`: a screenshot taken with the redaction on shows placeholders.
        @MainActor
        private static func unreadComplications(_ state: ComplicationState) -> some View {
            VStack(spacing: 10) {
                UnreadComplicationView(state: state, family: .accessoryCircular)
                    .frame(width: 50, height: 50)
                UnreadComplicationView(state: state, family: .accessoryCorner)
                    .frame(width: 50, height: 50)
                UnreadComplicationView(state: state, family: .accessoryInline)
                    .font(.footnote)
            }
        }
    }

#endif
