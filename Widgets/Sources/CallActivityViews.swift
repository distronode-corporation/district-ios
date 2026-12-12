import ActivityKit
import SwiftUI
import WidgetKit

extension CallActivityContent {
    /// The content of the activity this context draws. ⚠️ What it says is decided in
    /// `App/LiveActivity/CallActivityContent.swift`, where the app's tests read it.
    init(_ context: ActivityViewContext<DistrictCallActivityAttributes>) {
        self.init(attributes: context.attributes, state: context.state, stale: context.isStale)
    }
}

/// The Lock Screen banner, and the watch's Smart Stack.
///
/// ⚠️ THE WATCH ASKS FOR `.small`; the Lock Screen is `.medium`.
struct CallActivityLockScreen: View {
    @Environment(\.activityFamily) private var family
    let context: ActivityViewContext<DistrictCallActivityAttributes>

    var body: some View {
        let call = CallActivityContent(context)
        switch family {
        case .small:
            CallActivitySmall(call: call)
        default:
            CallActivityBanner(call: call, lineLimit: 2)
        }
    }
}

struct CallActivityBanner: View {
    let call: CallActivityContent
    let lineLimit: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                CallActivityGlyph(call: call)
                Text(call.caller)
                    .font(.headline)
                    .lineLimit(1)
                Spacer(minLength: 8)
                CallActivityClock(call: call)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            CallActivityDetail(call: call, lineLimit: lineLimit)
        }
        .padding(16)
    }
}

/// The Apple Watch Smart Stack: the caller, the status, and the latest line in one line.
struct CallActivitySmall: View {
    let call: CallActivityContent

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                CallActivityGlyph(call: call)
                Text(call.caller)
                    .font(.headline)
                    .lineLimit(1)
            }
            Text(call.smallLine)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
    }
}

/// The status, the latest line, and a note when the activity is out of date.
struct CallActivityDetail: View {
    let call: CallActivityContent
    let lineLimit: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(call.status)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let line = call.line {
                Text(CallActivityContent.attributed(speaker: call.speaker, line: line))
                    .font(.callout)
                    .lineLimit(lineLimit)
            }
            if call.stale {
                Text(WidgetCopy.stale)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The time on the call: counting up while it goes, the end time once over.
///
/// ⚠️ THE COMPACT ISLAND IS NARROW, AND ONLY THE RUNNING TIMER IS CAPPED. A `Text(timerInterval:)`
/// sizes itself for the longest value it could show, so without a cap it pushes the island
/// wide; the end time is a fixed string and is never capped, or `12:53 p.m.` truncates to
/// `12:5…` (3.2.0 visual QA). In compact the end time drops its day period (`12:53`,
/// `13 h 19`): the Lock Screen and the expanded island beside it carry the full time.
struct CallActivityClock: View {
    let call: CallActivityContent
    var compact = false

    var body: some View {
        switch call.clock(compact: compact) {
        case .none:
            EmptyView()
        case let .ended(time):
            Text(time)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        case let .running(startedAt):
            Text(timerInterval: startedAt ... Date.distantFuture, countsDown: false)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: compact ? 44 : nil)
        }
    }
}

/// One symbol per phase (``CallActivityContent/symbol``), so the Dynamic Island's smallest
/// forms still say something.
struct CallActivityGlyph: View {
    let call: CallActivityContent

    var body: some View {
        Image(systemName: call.symbol)
            .foregroundStyle(Color.accentColor)
            .accessibilityHidden(true)
    }
}
