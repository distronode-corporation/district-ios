@testable import DistrictAIWatch
import Foundation
import XCTest

/// What the root, Home and the write rows decide (#154): the views only draw these, so this
/// is the watch's screen logic, read without a phone or a drawing.
@MainActor
final class WatchHomeModelTests: XCTestCase {
    override func tearDown() {
        WatchL10n.phoneLanguage = nil
        super.tearDown()
    }

    // MARK: - The root

    func testEachPhaseWithNothingToShowSaysOneThing() {
        XCTAssertEqual(
            WatchRootScreen(phase: .waiting),
            .notice(WatchNotice(symbol: "iphone", title: nil, message: WatchCopy.waitingForIphone))
        )
        XCTAssertEqual(
            WatchRootScreen(phase: .versionMismatch),
            .notice(WatchNotice(
                symbol: "arrow.down.app",
                title: WatchCopy.updateIphone,
                message: WatchCopy.updateIphoneBody
            ))
        )
        XCTAssertEqual(
            WatchRootScreen(phase: .signedOut),
            .notice(WatchNotice(
                symbol: "person.crop.circle",
                title: WatchCopy.signInOnIphone,
                message: WatchCopy.signInBody
            ))
        )
    }

    func testASnapshotIsHome() {
        let snapshot = Self.snapshot()
        XCTAssertEqual(WatchRootScreen(phase: .ready(snapshot)), .home(snapshot))
    }

    func testTheRootFollowsThePhonesFrench() {
        WatchL10n.phoneLanguage = "fr-CA"
        guard case let .notice(notice) = WatchRootScreen(phase: .signedOut) else {
            return XCTFail("signed out is a notice")
        }
        XCTAssertEqual(notice.title, "Connectez-vous sur l'iPhone")
    }

    // MARK: - Home

    /// ⛔ NO LIVE ROW FROM A PHONE THAT DOES NOT KNOW THE REQUEST, whatever it last listed.
    func testLiveRowsOnlyFromAPhoneThatSupportsThem() {
        let call = Self.liveCall()
        XCTAssertEqual(
            HomeScreen(snapshot: Self.snapshot(), liveSupported: false, liveCalls: [call]).liveCalls,
            []
        )
        XCTAssertEqual(
            HomeScreen(snapshot: Self.snapshot(), liveSupported: true, liveCalls: [call]).liveCalls,
            [call]
        )
        XCTAssertEqual(HomeScreen(snapshot: Self.snapshot(), liveSupported: true, liveCalls: []).liveCalls, [])
    }

    /// ⛔ NO LIVE ROW FROM ANOTHER WORKSPACE (#194): the live store still holds the previous
    /// workspace's calls until its next poll answers.
    func testLiveRowsOnlyFromTheSnapshotsWorkspace() {
        let here = Self.liveCall()
        let elsewhere = WatchLiveCall(
            id: "c_other", workspaceId: "ws_2", caller: "Jean", startedAt: nil, canWhisper: true
        )
        XCTAssertEqual(
            HomeScreen(snapshot: Self.snapshot(), liveSupported: true, liveCalls: [elsewhere, here]).liveCalls,
            [here]
        )
        var none = Self.snapshot()
        none.workspace = nil
        XCTAssertEqual(HomeScreen(snapshot: none, liveSupported: true, liveCalls: [here]).liveCalls, [])
    }

    func testTheUnreadRowIsHighlightedOnlyWhenSomethingIsUnread() {
        var snapshot = Self.snapshot()
        snapshot.unreadCount = 3
        XCTAssertEqual(Self.home(snapshot).unread, HomeScreen.Unread(count: 3, highlighted: true))
        snapshot.unreadCount = 0
        XCTAssertEqual(Self.home(snapshot).unread, HomeScreen.Unread(count: 0, highlighted: false))
        // A count the phone should never send is drawn as it came, and never as news.
        snapshot.unreadCount = -1
        XCTAssertEqual(Self.home(snapshot).unread, HomeScreen.Unread(count: -1, highlighted: false))
    }

    /// ⛔ UNKNOWN IS NOT ZERO: no unread row at all.
    func testAnUnreadableCountHasNoRow() {
        var snapshot = Self.snapshot()
        snapshot.unreadCount = nil
        XCTAssertNil(Self.home(snapshot).unread)
    }

    func testNoWorkspaceNamesNone() {
        var snapshot = Self.snapshot()
        snapshot.workspace = nil
        XCTAssertNil(Self.home(snapshot).workspaceName)
        XCTAssertEqual(Self.home(Self.snapshot()).workspaceName, "Plomberie Desrosiers")
    }

    // MARK: - Availability

    func testASwitchNamesItsWorkspaceAndShowsThePhonesValue() {
        let row = AvailabilityRowState(
            availability: Self.availability(available: false, canToggle: true),
            workspaceName: "Plomberie Desrosiers",
            write: nil
        )
        XCTAssertEqual(
            row,
            .toggle(
                isOn: false,
                title: "Available for calls",
                subtitle: "Calls in Plomberie Desrosiers",
                disabled: false
            )
        )
        XCTAssertTrue(row.showsWriteStatus)
    }

    /// ⛔ THE SWITCH WAITS WHILE A WRITE IS ON ITS WAY, and only then.
    func testTheSwitchIsDisabledOnlyWhileSending() {
        let availability = Self.availability(available: true, canToggle: true)
        func disabled(_ write: WatchWriteState?) -> Bool {
            guard case let .toggle(_, _, _, disabled) = AvailabilityRowState(
                availability: availability, workspaceName: "W", write: write
            ) else { return false }
            return disabled
        }
        XCTAssertTrue(disabled(.sending))
        XCTAssertFalse(disabled(nil))
        XCTAssertFalse(disabled(.unreachable))
        XCTAssertFalse(disabled(.succeeded("Done")))
        XCTAssertFalse(disabled(.failed(title: "Not changed", reason: "No")))
    }

    func testAReasonIsShownInsteadOfASwitch() {
        let row = AvailabilityRowState(
            availability: Self.availability(available: true, canToggle: false, note: "Viewers cannot change this."),
            workspaceName: "W",
            write: nil
        )
        XCTAssertEqual(row, .readOnly(text: WatchCopy.available, note: "Viewers cannot change this."))
        XCTAssertTrue(row.showsWriteStatus)
        XCTAssertEqual(
            AvailabilityRowState(
                availability: Self.availability(available: false, canToggle: false),
                workspaceName: "W",
                write: nil
            ),
            .readOnly(text: WatchCopy.notAvailable, note: nil)
        )
    }

    func testAnUnreadableAvailabilitySaysSoAndHasNoWriteRow() {
        let row = AvailabilityRowState(availability: nil, workspaceName: "W", write: .sending)
        XCTAssertEqual(row, .unreadable(WatchCopy.availabilityUnreadable))
        XCTAssertFalse(row.showsWriteStatus)
    }

    func testTheSwitchFollowsThePhonesFrench() {
        WatchL10n.phoneLanguage = "fr-CA"
        XCTAssertEqual(
            AvailabilityRowState(
                availability: Self.availability(available: true, canToggle: true),
                workspaceName: "Plomberie Desrosiers",
                write: nil
            ),
            .toggle(
                isOn: true,
                title: "Disponible pour les appels",
                subtitle: "Appels de l'espace Plomberie Desrosiers",
                disabled: false
            )
        )
    }

    /// An empty workspace name is the phone's to fix; the row draws what it was given.
    func testAnEmptyWorkspaceNameIsDrawnAsGiven() {
        guard case let .toggle(_, _, subtitle, _) = AvailabilityRowState(
            availability: Self.availability(available: true, canToggle: true), workspaceName: "", write: nil
        ) else { return XCTFail("a switch") }
        XCTAssertEqual(subtitle, "Calls in ")
    }

    /// ⛔ ONE AVAILABILITY WRITE KEY PER WORKSPACE (#194), so a write still on its way for one
    /// workspace does not disable the switch of the next.
    func testTheAvailabilityWriteKeyNamesItsWorkspace() {
        XCTAssertEqual(WriteKey.availability("ws_1"), "availability:ws_1")
        XCTAssertNotEqual(WriteKey.availability("ws_1"), WriteKey.availability("ws_2"))
    }

    // MARK: - A write's row

    /// ⛔ "iPhone NOT REACHABLE" IS A FAILURE WITH ITS OWN TITLE AND REASON.
    func testEachWriteStateHasItsRow() {
        XCTAssertEqual(WriteStatusDisplay(nil), .hidden)
        XCTAssertEqual(WriteStatusDisplay(.sending), .sending)
        XCTAssertEqual(WriteStatusDisplay(.succeeded("Reply sent")), .succeeded("Reply sent"))
        XCTAssertEqual(
            WriteStatusDisplay(.failed(title: "Reply not sent", reason: "No permission.")),
            .failed(title: "Reply not sent", reason: "No permission.")
        )
        XCTAssertEqual(
            WriteStatusDisplay(.unreachable),
            .failed(title: "iPhone not reachable", reason: "Keep your iPhone nearby and try again.")
        )
    }

    func testUnreachableFollowsThePhonesFrench() {
        WatchL10n.phoneLanguage = "fr-CA"
        XCTAssertEqual(
            WriteStatusDisplay(.unreachable),
            .failed(title: "iPhone injoignable", reason: "Gardez votre iPhone à proximité et réessayez.")
        )
    }

    // MARK: - Lists

    /// ⛔ nil IS NOT EMPTY.
    func testAListThePhoneCouldNotReadIsNotAnEmptyOne() {
        XCTAssertEqual(WatchList<Int>(nil), .couldNotLoad)
        XCTAssertEqual(WatchList<Int>([]), .empty)
        XCTAssertEqual(WatchList([1, 2]), .items([1, 2]))
    }

    // MARK: - Fixtures

    static func home(_ snapshot: WatchSnapshot) -> HomeScreen {
        HomeScreen(snapshot: snapshot, liveSupported: true, liveCalls: [])
    }

    static func availability(available: Bool, canToggle: Bool, note: String? = nil) -> WatchSnapshot.Availability {
        WatchSnapshot.Availability(workspaceId: "ws_1", available: available, canToggle: canToggle, note: note)
    }

    static func liveCall(canWhisper: Bool = true) -> WatchLiveCall {
        WatchLiveCall(
            id: "c_live",
            workspaceId: "ws_1",
            caller: "Marie Tremblay",
            startedAt: nil,
            canWhisper: canWhisper
        )
    }

    static func snapshot() -> WatchSnapshot {
        WatchSnapshot(
            protocolVersion: WatchSnapshot.currentProtocolVersion,
            generatedAt: Date(timeIntervalSince1970: 1_800_000_000),
            language: "en",
            signedIn: true,
            workspace: .init(id: "ws_1", name: "Plomberie Desrosiers"),
            availability: availability(available: true, canToggle: true),
            unreadCount: 2,
            calls: [],
            conversations: []
        )
    }
}
