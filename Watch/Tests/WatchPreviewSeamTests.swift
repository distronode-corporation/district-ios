#if DEBUG

    @testable import DistrictAIWatch
    import Foundation
    import XCTest

    /// The debug preview seam's made-up state (#154): each launch argument arms the store with
    /// what its screenshot needs, and nothing arms it without `-WatchPreview`.
    @MainActor
    final class WatchPreviewSeamTests: XCTestCase {
        func testNothingIsArmedWithoutThePreviewArgument() {
            let rig = BranchRig()
            XCTAssertFalse(WatchPreviewSeam.apply(to: rig.store, arguments: ["DistrictAIWatch"], now: Self.now))
            XCTAssertEqual(rig.store.phase, .waiting)
            XCTAssertTrue(rig.link.sent.isEmpty)
        }

        /// A flag with no value after it is no value, not the next flag.
        func testAnArgumentWithNoValueIsNone() {
            XCTAssertNil(WatchPreviewSeam.argument("-WatchPreview", in: ["app", "-WatchPreview"]))
            XCTAssertNil(WatchPreviewSeam.argument("-WatchPreview", in: []))
            XCTAssertEqual(WatchPreviewSeam.argument("-WatchPreview", in: ["-WatchPreview", "demo"]), "demo")
            let rig = BranchRig()
            XCTAssertFalse(WatchPreviewSeam.apply(to: rig.store, arguments: ["app", "-WatchPreview"], now: Self.now))
        }

        func testSignedOut() {
            let rig = BranchRig()
            XCTAssertTrue(Self.arm(rig, "-WatchPreview", "signedOut"))
            XCTAssertEqual(rig.store.phase, .signedOut)
        }

        func testUpdate() {
            let rig = BranchRig()
            XCTAssertTrue(Self.arm(rig, "-WatchPreview", "update"))
            XCTAssertEqual(rig.store.phase, .versionMismatch)
        }

        /// ⚠️ ANY OTHER MODE IS THE DEMO: a made-up workspace, calls, conversations and a live
        /// call, and nothing sent to a phone.
        func testTheDemoIsMadeUpAndSendsNothing() throws {
            let rig = BranchRig()
            XCTAssertTrue(Self.arm(rig, "-WatchPreview", "demo"))

            let snapshot = try XCTUnwrap(rig.store.snapshot)
            XCTAssertEqual(snapshot.workspace?.id, "ws_demo")
            XCTAssertEqual(snapshot.language, "en")
            XCTAssertEqual(snapshot.calls?.count, 3)
            XCTAssertEqual(snapshot.conversations?.first?.title, "Marie Tremblay")
            XCTAssertEqual(snapshot.generatedAt, Self.now)
            XCTAssertEqual(rig.store.writes, [:])
            XCTAssertEqual(rig.store.live.calls.map(\.id), ["c_live"])
            XCTAssertTrue(rig.store.live.liveSupported)
            XCTAssertEqual(rig.store.live.transcript?.lines.count, 2)
            XCTAssertNil(rig.store.live.transcript?.receipt)
            guard case let .card(card, asking)? = rig.store.live.cards["c1"] else {
                return XCTFail("the first call's card is made up too")
            }
            XCTAssertEqual(card.caller, "Marie Tremblay")
            XCTAssertFalse(asking)
            XCTAssertTrue(rig.link.sent.isEmpty)
        }

        func testTheDemoInFrench() throws {
            let rig = BranchRig()
            XCTAssertTrue(Self.arm(rig, "-WatchPreview", "demo", "-WatchPreviewLanguage", "fr-CA"))

            let snapshot = try XCTUnwrap(rig.store.snapshot)
            XCTAssertEqual(snapshot.language, "fr-CA")
            XCTAssertEqual(snapshot.calls?.first?.direction, "Entrant")
            XCTAssertEqual(rig.store.live.transcript?.lines.last?.speaker, "Appelant")
        }

        func testStaleIsTwentyFiveMinutesOld() throws {
            let rig = BranchRig()
            XCTAssertTrue(Self.arm(rig, "-WatchPreview", "demo", "-WatchPreviewStale"))
            XCTAssertEqual(try XCTUnwrap(rig.store.snapshot).generatedAt, Self.now.addingTimeInterval(-25 * 60))
        }

        func testTheReplyWriteStates() throws {
            let unreachable = BranchRig()
            XCTAssertTrue(Self.arm(unreachable, "-WatchPreview", "demo", "-WatchPreviewWrite", "unreachable"))
            let key = try WriteKey.reply(XCTUnwrap(unreachable.store.snapshot?.conversations?.first?.id))
            XCTAssertEqual(unreachable.store.writes, [key: .unreachable])

            let failed = BranchRig()
            XCTAssertTrue(Self.arm(failed, "-WatchPreview", "demo", "-WatchPreviewWrite", "failed"))
            XCTAssertEqual(
                failed.store.writes[key],
                .failed(
                    title: WatchCopy.replyNotSent,
                    reason: "You do not have permission to do that in this workspace."
                )
            )

            let french = BranchRig()
            XCTAssertTrue(Self.arm(
                french, "-WatchPreview", "demo", "-WatchPreviewLanguage", "fr-CA", "-WatchPreviewWrite", "failed"
            ))
            guard case let .failed(_, reason)? = french.store.writes[key] else { return XCTFail("a failure") }
            XCTAssertTrue(reason.hasPrefix("Vous n'avez pas la permission"))

            let unknown = BranchRig()
            XCTAssertTrue(Self.arm(unknown, "-WatchPreview", "demo", "-WatchPreviewWrite", "bogus"))
            XCTAssertEqual(unknown.store.writes, [:])
        }

        func testTheReceipts() {
            let receipt = { (arguments: [String]) -> WatchWhisperReceipt? in
                let rig = BranchRig()
                XCTAssertTrue(Self.arm(rig, arguments))
                return rig.store.live.transcript?.receipt
            }
            XCTAssertEqual(receipt(["-WatchPreview", "demo", "-WatchPreviewReceipt", "used"])?.applied, true)
            let notUsed = receipt(["-WatchPreview", "demo", "-WatchPreviewReceipt", "notUsed"])
            XCTAssertEqual(notUsed?.applied, false)
            XCTAssertNotNil(notUsed?.detail)
            let noAnswer = receipt(["-WatchPreview", "demo", "-WatchPreviewReceipt", "noAnswer"])
            XCTAssertEqual(noAnswer?.applied, false)
            XCTAssertNil(noAnswer?.detail)
            XCTAssertNil(receipt(["-WatchPreview", "demo", "-WatchPreviewReceipt", "bogus"]))
            let french = receipt([
                "-WatchPreview", "demo", "-WatchPreviewLanguage", "fr-CA", "-WatchPreviewReceipt", "used",
            ])
            XCTAssertEqual(french?.headline, "Votre réceptionniste a utilisé votre consigne.")
        }

        // MARK: - Fixtures

        static let now = Date(timeIntervalSince1970: 1_800_000_000)

        static func arm(_ rig: BranchRig, _ arguments: String...) -> Bool {
            arm(rig, arguments)
        }

        static func arm(_ rig: BranchRig, _ arguments: [String]) -> Bool {
            WatchPreviewSeam.apply(to: rig.store, arguments: ["DistrictAIWatch"] + arguments, now: now)
        }
    }

#endif
