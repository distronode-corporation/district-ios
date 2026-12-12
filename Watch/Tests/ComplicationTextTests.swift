@testable import DistrictAIWatch
import Foundation
import XCTest

/// What the availability complication says and draws, and what both complications' timeline
/// reads from the App Group (#154, #155). The complication extension only hands these to
/// WidgetKit.
@MainActor
final class ComplicationTextTests: XCTestCase {
    override func tearDown() {
        WatchL10n.phoneLanguage = nil
        super.tearDown()
    }

    // MARK: - Availability

    func testAvailableAndAwayInTheirWorkspace() {
        let available = Self.state(available: true)
        XCTAssertEqual(available.availabilitySymbol, "phone.fill")
        XCTAssertEqual(available.availabilityWord, "Available")
        XCTAssertEqual(available.availabilityInline, "Available · Plomberie Desrosiers")
        XCTAssertEqual(available.availabilitySubtitle, "Plomberie Desrosiers")

        let away = Self.state(available: false)
        XCTAssertEqual(away.availabilitySymbol, "phone.down.fill")
        XCTAssertEqual(away.availabilityWord, "Not available")
        XCTAssertEqual(away.availabilityHeadline, "Not available")
        XCTAssertEqual(away.availabilityInline, "Not available · Plomberie Desrosiers")
    }

    /// Not yet known: a question, and the way to find out. ⚠️ The headline takes the short form,
    /// the word the long one.
    func testUnknownAvailabilityAsksToOpenThePhone() {
        let unknown = Self.state(available: nil)
        XCTAssertEqual(unknown.availabilitySymbol, "phone.badge.questionmark")
        XCTAssertEqual(unknown.availabilityWord, "Open District AI on your iPhone")
        XCTAssertEqual(unknown.availabilityHeadline, "Open on iPhone")
        XCTAssertEqual(unknown.availabilityInline, "Open District AI on your iPhone")
    }

    /// ⛔ SIGNED OUT SHOWS NOTHING OF THE ACCOUNT, even what an older state still carries.
    func testSignedOutShowsNothingOfTheAccount() {
        var signedOut = Self.state(available: true)
        signedOut.signedIn = false
        XCTAssertEqual(signedOut.availabilitySymbol, "phone.badge.questionmark")
        XCTAssertEqual(signedOut.availabilityWord, "Signed out")
        XCTAssertEqual(signedOut.availabilityHeadline, "Signed out")
        XCTAssertEqual(signedOut.availabilityInline, "Signed out")
        XCTAssertNil(signedOut.availabilitySubtitle)
    }

    func testNoWorkspaceNameIsTheWordAlone() {
        var nameless = Self.state(available: true)
        nameless.workspaceName = nil
        XCTAssertEqual(nameless.availabilityInline, "Available")
        XCTAssertNil(nameless.availabilitySubtitle)
    }

    func testAvailabilityFollowsThePhonesFrench() {
        WatchL10n.phoneLanguage = "fr-CA"
        XCTAssertEqual(Self.state(available: true).availabilityInline, "Disponible · Plomberie Desrosiers")
        XCTAssertEqual(Self.state(available: false).availabilityHeadline, "Non disponible")
        XCTAssertEqual(Self.state(available: nil).availabilityHeadline, "Ouvrir sur l'iPhone")
    }

    // MARK: - The timeline

    func testNothingStoredReadsAsUnknownWithNoRelevance() throws {
        let (defaults, suite) = try Self.defaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let reading = ComplicationState.reading(kind: ComplicationState.widgetKind, from: defaults, at: Self.now)

        XCTAssertEqual(reading, ComplicationReading(state: .unknown, relevance: .none))
        XCTAssertNil(WatchL10n.phoneLanguage)
    }

    /// A build signed without the App Group has no defaults at all: the same unknown state.
    func testNoAppGroupReadsAsUnknown() {
        let reading = ComplicationState.reading(kind: ComplicationState.unreadWidgetKind, from: nil, at: Self.now)
        XCTAssertEqual(reading.state, .unknown)
        XCTAssertEqual(reading.relevance, .none)
    }

    func testACorruptStateReadsAsUnknown() throws {
        let (defaults, suite) = try Self.defaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Data("not json".utf8), forKey: ComplicationState.defaultsKey)

        XCTAssertEqual(
            ComplicationState.reading(kind: ComplicationState.widgetKind, from: defaults, at: Self.now).state,
            .unknown
        )
    }

    /// ⚠️ THE EXTENSION HAS NO SESSION: the phone's language comes from the state, and the
    /// complication's words follow it.
    func testTheReadingTakesThePhonesLanguage() throws {
        let (defaults, suite) = try Self.defaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        var state = Self.state(available: true)
        state.language = "fr-CA"
        state.save(to: defaults)

        let reading = ComplicationState.reading(kind: ComplicationState.widgetKind, from: defaults, at: Self.now)

        XCTAssertEqual(WatchL10n.phoneLanguage, "fr-CA")
        XCTAssertEqual(reading.state.availabilityInline, "Disponible · Plomberie Desrosiers")
    }

    /// Each kind gets its own relevance from the same state.
    func testTheRelevanceIsTheKinds() throws {
        let (defaults, suite) = try Self.defaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        var state = Self.state(available: true)
        state.unreadCount = 3
        state.availabilityChangedAt = Self.now.addingTimeInterval(-60)
        state.save(to: defaults)

        let unread = ComplicationState.reading(kind: ComplicationState.unreadWidgetKind, from: defaults, at: Self.now)
        let availability = ComplicationState.reading(kind: ComplicationState.widgetKind, from: defaults, at: Self.now)

        XCTAssertEqual(unread.relevance, state.relevance(forKind: ComplicationState.unreadWidgetKind, at: Self.now))
        XCTAssertEqual(availability.relevance, ComplicationRelevance(score: 100, duration: 29 * 60))
        XCTAssertNotEqual(unread.relevance, availability.relevance)
    }

    /// ⚠️ THE FACE EDITOR'S SAMPLE IS MADE UP: a placeholder name and count, never a real one.
    func testThePlaceholderIsMadeUp() {
        XCTAssertEqual(
            ComplicationState.placeholder,
            ComplicationState(signedIn: true, workspaceName: "District", available: true, language: nil, unreadCount: 2)
        )
        XCTAssertNil(ComplicationState.placeholder.availabilityChangedAt)
    }

    // MARK: - Fixtures

    static let now = Date(timeIntervalSince1970: 1_800_000_000)

    static func state(available: Bool?) -> ComplicationState {
        ComplicationState(signedIn: true, workspaceName: "Plomberie Desrosiers", available: available, language: "en")
    }

    static func defaults() throws -> (UserDefaults, String) {
        let suite = "ComplicationTextTests.\(UUID().uuidString)"
        return try (XCTUnwrap(UserDefaults(suiteName: suite)), suite)
    }
}
