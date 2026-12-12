import SwiftUI
import WidgetKit

/// The availability complication, in each accessory family. Compiled into the widget and,
/// for the debug preview screen only, into the watch app. ⚠️ What it says is decided in
/// `ComplicationText.swift`, where the watch tests read it; this only draws it.
///
/// ⛔ AVAILABILITY ONLY: the unread count is its own, opt-in complication
/// (``UnreadComplicationView``). See ``ComplicationState``.
struct ComplicationView: View {
    let state: ComplicationState
    let family: WidgetFamily

    var body: some View {
        switch family {
        case .accessoryRectangular:
            rectangular
        case .accessoryInline:
            Text(state.availabilityInline)
        default:
            circular
        }
    }

    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            Image(systemName: state.availabilitySymbol)
                .font(.title3)
                .widgetAccentable()
        }
        .accessibilityLabel(state.availabilityInline)
    }

    private var rectangular: some View {
        HStack(alignment: .center, spacing: 6) {
            Image(systemName: state.availabilitySymbol)
                .font(.title3)
                .widgetAccentable()
            VStack(alignment: .leading, spacing: 0) {
                Text(state.availabilityHeadline)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if let name = state.availabilitySubtitle {
                    Text(name)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The opt-in unread complication, in each accessory family. Compiled like
/// ``ComplicationView``.
///
/// ⛔ A COUNT AND NOTHING ELSE: no sender, no preview, no workspace name. ⛔ AND THE COUNT IS
/// `.privacySensitive()`, so watchOS redacts it on a lowered wrist and a locked watch. The
/// words around it ("Unread", the signed-out sentence) say nothing about anybody.
struct UnreadComplicationView: View {
    let state: ComplicationState
    let family: WidgetFamily

    var body: some View {
        switch family {
        case .accessoryInline:
            Text(state.unreadInline)
                .privacySensitive()
        case .accessoryCorner:
            corner
        default:
            circular
        }
    }

    private static let symbol = "envelope.fill"

    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            if let count = state.shownUnreadCount {
                VStack(spacing: 0) {
                    Image(systemName: Self.symbol)
                        .font(.caption2)
                        .widgetAccentable()
                    Text(ComplicationState.unreadBadge(count))
                        .font(.title3.bold())
                        .minimumScaleFactor(0.6)
                        .privacySensitive()
                }
            } else {
                Image(systemName: Self.symbol)
                    .font(.title3)
                    .widgetAccentable()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(state.unreadInline)
    }

    private var corner: some View {
        Group {
            if let count = state.shownUnreadCount {
                Text(ComplicationState.unreadBadge(count))
                    .font(.title2.bold())
                    .minimumScaleFactor(0.6)
                    .privacySensitive()
            } else {
                Image(systemName: Self.symbol)
                    .font(.title3)
            }
        }
        .widgetAccentable()
        .widgetLabel(WatchCopy.unread)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(state.unreadInline)
    }
}
