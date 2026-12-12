@testable import DistrictAI
import Foundation
import XCTest

/// The Home Screen widget's timeline and figures, and the widget extension's language, decided
/// in the shared code so they can be tested here (#155). The extension only hands these to
/// WidgetKit and draws them.
final class WidgetSummaryTests: XCTestCase {
    private static let now = Date(timeIntervalSince1970: 1_800_000_000)

    private static func snapshot(callsReadAt: Date? = now) -> WidgetSnapshot {
        WidgetSnapshot(
            workspaceId: "ws-north",
            workspaceName: "Northside Roofing",
            unreadMessages: 4,
            callsThisWeek: 19,
            callsReadAt: callsReadAt,
            updatedAt: now
        )
    }

    // MARK: - The timeline

    /// Nothing stored, or nothing readable, is one signed-out moment, now.
    func testNoSnapshotIsOneSignedOutMoment() {
        XCTAssertEqual(
            WidgetSummary.timeline(for: nil, from: Self.now),
            [WidgetSummary.Moment(date: Self.now, snapshot: nil)]
        )
    }

    /// A fresh call count is shown now and turns into a dash when it expires, and the widget
    /// asks for nothing after that.
    func testAFreshCountIsShownUntilItExpires() {
        let expiry = Self.now.addingTimeInterval(WidgetSnapshot.callsMaxAge)
        var dashed = Self.snapshot()
        dashed.callsThisWeek = nil
        XCTAssertEqual(WidgetSummary.timeline(for: Self.snapshot(), from: Self.now), [
            WidgetSummary.Moment(date: Self.now, snapshot: Self.snapshot()),
            WidgetSummary.Moment(date: expiry, snapshot: dashed),
        ])
    }

    /// ⚠️ AN EXPIRED OR UNDATED COUNT IS A DASH AT ONCE, and nothing more is scheduled.
    func testAnExpiredOrUndatedCountIsOneMomentWithADash() {
        let old = Self.snapshot(callsReadAt: Self.now.addingTimeInterval(-WidgetSnapshot.callsMaxAge))
        let timeline = WidgetSummary.timeline(for: old, from: Self.now)
        XCTAssertEqual(timeline.count, 1)
        XCTAssertNil(timeline.first?.snapshot?.callsThisWeek)
        XCTAssertEqual(timeline.first?.snapshot?.unreadMessages, 4)

        let undated = WidgetSummary.timeline(for: Self.snapshot(callsReadAt: nil), from: Self.now)
        XCTAssertEqual(undated.count, 1)
        XCTAssertNil(undated.first?.snapshot?.callsThisWeek)
    }

    func testTheGalleryMomentIsTheSnapshotAsShownNow() {
        XCTAssertEqual(
            WidgetSummary.moment(for: Self.snapshot(), at: Self.now),
            WidgetSummary.Moment(date: Self.now, snapshot: Self.snapshot())
        )
        let later = Self.now.addingTimeInterval(WidgetSnapshot.callsMaxAge + 1)
        XCTAssertNil(WidgetSummary.moment(for: Self.snapshot(), at: later).snapshot?.callsThisWeek)
        XCTAssertEqual(
            WidgetSummary.moment(for: nil, at: Self.now),
            WidgetSummary.Moment(date: Self.now, snapshot: nil)
        )
    }

    /// ⚠️ THE GALLERY'S SAMPLE IS MADE UP: the product's name and zeros, no workspace.
    func testThePlaceholderIsMadeUp() {
        let placeholder = WidgetSummary.placeholder(at: Self.now)
        XCTAssertEqual(placeholder.date, Self.now)
        XCTAssertEqual(
            placeholder.snapshot,
            WidgetSnapshot(
                workspaceId: nil,
                workspaceName: "District AI",
                unreadMessages: 0,
                callsThisWeek: 0,
                callsReadAt: Self.now,
                updatedAt: Self.now
            )
        )
    }

    // MARK: - What it draws

    /// No snapshot, or one naming no workspace, is the signed-out face.
    func testOnlyANamedWorkspaceIsDrawn() {
        XCTAssertEqual(WidgetSummary.workspaceName(of: Self.snapshot()), "Northside Roofing")
        XCTAssertNil(WidgetSummary.workspaceName(of: nil))
        XCTAssertNil(WidgetSummary.workspaceName(of: WidgetSnapshot(workspaceId: "ws-north", updatedAt: Self.now)))
    }

    /// ⚠️ A COUNT NOT READ YET IS A HYPHEN, NEVER ZERO; a large one is grouped in the widget's
    /// language.
    func testAFigureIsGroupedOrAHyphen() {
        let english = Locale(identifier: "en_CA")
        XCTAssertEqual(WidgetSummary.figure(nil, locale: english), "-")
        XCTAssertEqual(WidgetSummary.figure(0, locale: english), "0")
        XCTAssertEqual(WidgetSummary.figure(1234, locale: english), "1,234")
        XCTAssertEqual(WidgetSummary.figure(-3, locale: english), "-3")

        let french = WidgetSummary.figure(1234, locale: Locale(identifier: "fr_CA"))
        XCTAssertFalse(french.contains(","), french)
        XCTAssertEqual(french.filter(\.isNumber), "1234")
        XCTAssertEqual(WidgetSummary.figure(nil, locale: Locale(identifier: "fr_CA")), "-")
    }

    func testAFigureFollowsTheWidgetsLanguage() {
        XCTAssertEqual(
            WidgetL10n.withLocale(.frCA) { WidgetSummary.figure(1234) },
            WidgetSummary.figure(1234, locale: Locale(identifier: "fr_CA"))
        )
        XCTAssertEqual(
            WidgetL10n.withLocale(.en) { WidgetSummary.figure(1234) },
            "1,234"
        )
    }

    // MARK: - The extension's language

    /// ⚠️ THE FIRST TAG DECIDES, and any French is Canadian French.
    func testTheFirstPreferredLanguageDecides() {
        XCTAssertEqual(WidgetL10n.resolve(["fr-CA", "en"]), .frCA)
        XCTAssertEqual(WidgetL10n.resolve(["FR-fr"]), .frCA)
        XCTAssertEqual(WidgetL10n.resolve(["fr"]), .frCA)
        XCTAssertEqual(WidgetL10n.resolve(["en-CA", "fr-CA"]), .en)
        XCTAssertEqual(WidgetL10n.resolve(["es"]), .en)
        XCTAssertEqual(WidgetL10n.resolve([]), .en)
        XCTAssertEqual(WidgetL10n.resolve([""]), .en)
    }

    /// A pin holds for its body only, nests, and leaves the bundle's language after it.
    func testAPinHoldsForItsBodyOnly() {
        let bundles = WidgetL10n.copyLocale
        WidgetL10n.withLocale(.frCA) {
            XCTAssertEqual(WidgetL10n.copyLocale, .frCA)
            XCTAssertEqual(WidgetL10n.locale.identifier, "fr_CA")
            XCTAssertEqual(WidgetCopy.summaryUnread, "Non lus")
            WidgetL10n.withLocale(.en) {
                XCTAssertEqual(WidgetCopy.summaryUnread, "Unread")
                XCTAssertEqual(WidgetL10n.locale.identifier, "en_CA")
            }
            XCTAssertEqual(WidgetL10n.copyLocale, .frCA)
        }
        XCTAssertEqual(WidgetL10n.copyLocale, bundles)
    }

    /// A body that throws still ends the pin.
    func testAPinEndsWhenItsBodyThrows() {
        struct Boom: Error {}
        let bundles = WidgetL10n.copyLocale
        XCTAssertThrowsError(try WidgetL10n.withLocale(.frCA) { throw Boom() })
        XCTAssertEqual(WidgetL10n.copyLocale, bundles)
    }

    /// The signed-out face and the labels, in both languages.
    func testTheSummaryWordsInBothLanguages() {
        WidgetL10n.withLocale(.en) {
            XCTAssertEqual(WidgetCopy.summarySignedOut, "Open District AI to see your workspace.")
            XCTAssertEqual(WidgetCopy.summaryCallsWeek, "Calls, 7 days")
        }
        WidgetL10n.withLocale(.frCA) {
            XCTAssertEqual(WidgetCopy.summarySignedOut, "Ouvrez District AI pour voir votre espace de travail.")
            XCTAssertEqual(WidgetCopy.summaryCallsWeek, "Appels, 7 jours")
            XCTAssertEqual(WidgetCopy.stale, "Aucune mise à jour récente")
        }
        XCTAssertTrue(WIDGET_FR_COMPLETE)
    }
}
