@testable import DistrictAI
import DistrictAuthCore
import DistrictL10n
import SnapshotTesting
import SwiftUI
import XCTest

/// The base of the screen snapshot tests: a screen built from a real ``AppContainer`` over a
/// ``FixtureTransport``, drawn in a window once its reads have settled, and compared with the
/// committed reference image for each language and device size.
///
/// ⛔ A REFERENCE IS RECORDED ON CI, NEVER ON A DEVELOPER'S MAC. The image depends on the
/// simulator runtime and the host's rendering, and CI's macos-26 runner is the machine that
/// judges it. A missing reference is recorded and FAILS the run (swift-snapshot-testing's
/// `.missing` mode); the `app` job uploads the new images as the `snapshots-*` artifact, and
/// they are committed from there. A reference that changes is reviewed as an image diff.
///
/// ⚠️ ENGLISH AND FRENCH ARE SET ON ``L10nRuntime/locale`` ITSELF, not through the task-local
/// override: SwiftUI evaluates a body outside the test's task, where a task-local is not set.
/// XCTest runs these one at a time, and ``tearDown()`` puts English back for the tests after.
///
/// ⚠️ EVERY DRAWING IS LIGHT, AT THE `.large` TEXT SIZE, AT ONE PIXEL PER POINT, WITH NO SAFE
/// AREA, whatever the simulator or another test in the bundle has set (one did change the text
/// size, and one screen was drawn larger on CI), so a reference depends on neither the machine
/// nor the order the tests run in. 1x keeps every word legible and each image small in git.
///
/// ⚠️ THE TIME ZONE IS FIXED (Toronto, the service's own) so an absolute time draws the same on
/// every runner, and animations are off so nothing is drawn halfway. ⛔ IT IS THE SYSTEM ZONE
/// THAT IS PINNED (``SystemTimeZonePin``), not only `NSTimeZone.default`, which no date on
/// screen reads (#189).
@MainActor
class ScreenSnapshotTestCase: XCTestCase {
    /// The sizes every screen is drawn at: an iPhone 13 in portrait and an iPad Pro 11 in landscape.
    enum Device: String, CaseIterable {
        case iPhone
        case iPad

        var config: ViewImageConfig {
            switch self {
            case .iPhone: .iPhone13
            case .iPad: .iPadPro11
            }
        }
    }

    /// A signed-in session for the container, so the bearer closure has a token to attach.
    static let session = UITestSession(
        tokens: NativeTokens(
            accessToken: "snapshot-access",
            accessTokenExpiresAt: 4_102_444_800_000,
            refreshToken: "snapshot-refresh",
            refreshTokenExpiresAt: 4_102_444_800_000
        ),
        deviceId: "device_snapshot",
        baseURL: nil
    )

    /// The process's time zone before this test pinned it, put back in ``tearDown()``.
    private var savedTimeZone: SystemTimeZonePin.Saved?

    override func setUp() async throws {
        try await super.setUp()
        savedTimeZone = SystemTimeZonePin.pin("America/Toronto")
        UIView.setAnimationsEnabled(false)
    }

    override func tearDown() async throws {
        if let savedTimeZone {
            SystemTimeZonePin.restore(savedTimeZone)
        }
        L10nRuntime.locale = .en
        UITestSession.inProcess = nil
        UIView.setAnimationsEnabled(true)
        try await super.tearDown()
    }

    /// A container signed in as ``session`` that sends every request to `transport`.
    func container(_ transport: FixtureTransport) async throws -> AppContainer {
        UITestSession.inProcess = Self.session
        let container = try AppContainer(
            baseURL: XCTUnwrap(URL(string: "https://snapshot.invalid")),
            microphone: FakeMicrophoneAccess(status: .granted),
            transport: transport
        )
        // ⚠️ THE SESSION IS ADOPTED IN A TASK THE CONTAINER STARTS, so wait for it rather than
        // let the screen's first read race it and draw "signed out".
        for _ in 0 ..< 200 {
            if case .available = await container.coordinator.accessToken() {
                return container
            }
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTFail("the snapshot session was never adopted")
        return container
    }

    /// Draws the screen `make` builds in every language and device and compares each drawing
    /// with its reference, `<test>.<device>-<language>.png`.
    ///
    /// - Parameters:
    ///   - replies: the transport's overrides; a fresh transport is made for every drawing, so
    ///     one drawing's writes or reads cannot leak into the next.
    ///   - expectAllAnswered: fails the test if the screen asked for a path with no reply,
    ///     which would have drawn a failure state nobody chose.
    ///   - ownsNavigation: the screen brings its own `NavigationStack` (a sheet such as the setup
    ///     wizard, or the shell, whose tabs each hold one), so the harness does not wrap it in
    ///     another (#161).
    func assertScreen(
        _ replies: [String: FixtureTransport.Reply] = [:],
        sequences: [String: [FixtureTransport.Reply]] = [:],
        devices: [Device] = Device.allCases,
        locales: [L10nLocale] = [.en, .frCA],
        expectAllAnswered: Bool = true,
        ownsNavigation: Bool = false,
        file: StaticString = #filePath,
        testName: String = #function,
        line: UInt = #line,
        _ make: @escaping (AppContainer) -> some View
    ) async throws {
        // ⛔ JUDGED ON THE iPHONE SIMULATOR ONLY. The iPad leg's simulator lays out at 2x, and
        // pinning the layout's scale in the window changed how text rasterised depending on
        // what ran before (CI runs 45839096836 and 45839155803), so the references, the iPad
        // layouts included, are drawn and compared on the iPhone leg, which runs everywhere.
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom == .pad, "snapshots are compared on the iPhone simulator")
        for locale in locales {
            for device in devices {
                L10nRuntime.locale = locale
                let transport = FixtureTransport(replies, sequences: sequences)
                let container = try await container(transport)
                let controller = UIHostingController(
                    rootView: Self.navigation(make(container), owned: ownsNavigation)
                        .environment(\.dynamicTypeSize, .large)
                        .transaction { $0.animation = nil }
                )
                // ⛔ NO SAFE AREA FROM THE DEVICE: the drawing is the same on any simulator the
                // job picks, the iPad leg's included.
                controller.safeAreaRegions = []
                let before = transport.requestCount
                let window = try present(controller, device: device)
                await settle(transport, after: before)
                if expectAllAnswered {
                    XCTAssertEqual(transport.unanswered, [], "unstubbed requests", file: file, line: line)
                }
                guard let drawing = await Self.steadyRender(window).flatMap(Self.asStored) else {
                    XCTFail("\(device.rawValue)-\(locale): the window could not be drawn", file: file, line: line)
                    window.isHidden = true
                    window.rootViewController = nil
                    window.windowScene = nil
                    continue
                }
                assertSnapshot(
                    of: drawing,
                    as: .image(precision: 0.995, perceptualPrecision: 0.98),
                    named: "\(device.rawValue)-\(locale == .frCA ? "fr-CA" : "en")",
                    file: file,
                    testName: testName,
                    line: line
                )
                // ⛔ DETACHED FROM THE SCENE, NOT ONLY HIDDEN. A hidden window stays in the scene, and
                // after a few hundred drawings on CI the later ones lost their glass, their large
                // titles and sometimes everything (run 45884906886 against run 45885167945), so a
                // drawing depended on how many came before it in the process.
                window.isHidden = true
                window.rootViewController = nil
                window.windowScene = nil
            }
        }
    }

    /// The screen in the harness's `NavigationStack`, or as it is when it brings its own.
    ///
    /// ⚠️ INLINE TITLES: the space under a large title came out 5 points taller in a long run
    /// than in a short one (runs 45891588712 and 45891796773), so a drawing depended on what ran
    /// before it. An inline title has no such gap.
    ///
    /// ⛔ ONE STACK, NEVER TWO. A screen with its own stack inside the harness's drew its bar
    /// below an empty one, and on CI's runner some of those screens (the setup wizard's later
    /// steps, the phone's tab shell) drew as an empty frame (#161).
    @ViewBuilder
    static func navigation(_ screen: some View, owned: Bool) -> some View {
        if owned {
            screen
        } else {
            NavigationStack { screen.toolbarTitleDisplayMode(.inline) }
        }
    }

    /// ⛔ THE SETTLED WINDOW ITSELF IS DRAWN, NEVER RE-HOSTED. swift-snapshot-testing's
    /// view-controller strategy moves the controller into a window of its own, which makes the
    /// screen disappear and appear again: its `.task` restarts, and a screen that shows its
    /// skeleton while it reads was sometimes drawn mid-read (measured: 3 to 4 of 112 drawings
    /// per local run). Drawing this window at one point per pixel has no such race.
    ///
    /// ⛔ `drawHierarchy`, NOT `layer.render`: the layer renderer cannot draw iOS 26's glass and
    /// material layers, so screens built on them (toolbars, the tab bar, the setup wizard) came
    /// out blank.
    ///
    /// ⛔ NIL WHEN `drawHierarchy` SAYS IT COULD NOT DRAW: an incomplete image must never be
    /// recorded or compared.
    private static func render(_ window: UIWindow) -> UIImage? {
        window.layoutIfNeeded()
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        var drawn = false
        let image = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
            drawn = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        return drawn ? image : nil
    }

    /// The window drawn once three drawings 100 ms apart are the same, at most three seconds on.
    ///
    /// ⛔ A QUIET TRANSPORT IS NOT A DRAWN SCREEN. Locally, a list whose read had been answered
    /// was still drawn as its skeleton about once in thirty runs, the rows landing a moment
    /// later; waiting for the picture itself to stop changing closes that gap.
    private static func steadyRender(_ window: UIWindow) async -> UIImage? {
        var image = render(window)
        var same = 0
        for _ in 0 ..< 30 {
            try? await Task.sleep(for: .milliseconds(100))
            let next = render(window)
            same = next != nil && next?.pngData() == image?.pngData() ? same + 1 : 0
            image = next
            if same >= 2 {
                break
            }
        }
        return image
    }

    /// The drawing as its reference is kept: written as a PNG and read back.
    ///
    /// ⛔ COMPARED LIKE FOR LIKE, OR THE TOLERANCE IS ZERO. The renderer's image is wide colour,
    /// and in memory it is not laid out like a PNG read from disk. swift-snapshot-testing checks
    /// the pair byte for byte in a common format, where they agree, but hands the RAW pair to its
    /// perceptual check, which scored a 14-pixel antialiasing difference at a switch as 3.7% of
    /// the screen differing, at a delta E of 26 (run 45909792980). Read back from PNG, the same
    /// pair has no pixel over the threshold (largest delta E 0.04), so the stated precision is
    /// the precision applied. The PNG written for a new reference is unchanged.
    static func asStored(_ image: UIImage) -> UIImage? {
        image.pngData().flatMap { UIImage(data: $0) }
    }

    /// A window of the device's size, with its traits set on the window rather than taken from
    /// the simulator: light, the `.large` text size, and the device's size classes.
    private func present(_ controller: UIViewController, device: Device) throws -> UIWindow {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: device.config.size ?? .zero)
        window.overrideUserInterfaceStyle = .light
        window.traitOverrides.preferredContentSizeCategory = .large
        window.traitOverrides.horizontalSizeClass = device == .iPad ? .regular : .compact
        window.traitOverrides.verticalSizeClass = .regular
        window.rootViewController = controller
        window.isHidden = false
        window.layoutIfNeeded()
        return window
    }

    /// Waits for the screen's first request, then until no request is in flight and none has
    /// started for a run of short yields, so the drawing is of the settled state.
    ///
    /// ⛔ QUIET BEFORE THE FIRST REQUEST IS NOT SETTLED. A screen's `.task` can start well after
    /// the window appears on a loaded runner, and a wait that counted quiet from the start drew
    /// skeletons as references. A screen that reads nothing is drawn after two seconds.
    private func settle(_ transport: FixtureTransport, after before: Int) async {
        for _ in 0 ..< 100 where transport.requestCount == before {
            try? await Task.sleep(for: .milliseconds(20))
        }
        var quiet = 0
        var lastCount = -1
        for _ in 0 ..< 400 {
            try? await Task.sleep(for: .milliseconds(20))
            let count = transport.requestCount
            if transport.inFlight == 0, count == lastCount {
                quiet += 1
                if quiet >= 10 {
                    return
                }
            } else {
                quiet = 0
            }
            lastCount = count
        }
    }
}

/// The comparison ``ScreenSnapshotTestCase/asStored(_:)`` sets up: a few different pixels
/// pass at the harness's precision, a real difference still fails, and the stored image is
/// the drawing pixel for pixel.
@MainActor
final class ScreenSnapshotStoredComparisonTests: XCTestCase {
    private let harness = Diffing<UIImage>.image(precision: 0.995, perceptualPrecision: 0.98)

    /// A wide-colour drawing like the harness's own: one point per pixel, opaque, a Display P3
    /// green outside sRGB, with an optional block painted over it.
    private func drawing(block: CGRect? = nil, color: UIColor = .white) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: 200, height: 200), format: format).image { context in
            UIColor(displayP3Red: 0.2, green: 0.85, blue: 0.3, alpha: 1).setFill()
            context.fill(CGRect(x: 0, y: 0, width: 200, height: 200))
            if let block {
                color.setFill()
                context.fill(block)
            }
        }
    }

    func testStoredIsTheSameImage() throws {
        let raw = drawing()
        let stored = try XCTUnwrap(ScreenSnapshotTestCase.asStored(raw))
        XCTAssertEqual(stored.size, raw.size)
        XCTAssertNil(Diffing<UIImage>.image().diff(stored, raw), "the round trip changed a pixel")
    }

    func testAFewDifferentPixelsPass() throws {
        let reference = try XCTUnwrap(ScreenSnapshotTestCase.asStored(drawing()))
        let shifted = try XCTUnwrap(
            ScreenSnapshotTestCase.asStored(drawing(block: CGRect(x: 120, y: 60, width: 3, height: 3)))
        )
        XCTAssertNil(harness.diff(reference, shifted))
    }

    func testARealDifferenceFails() throws {
        let reference = try XCTUnwrap(ScreenSnapshotTestCase.asStored(drawing()))
        let changed = try XCTUnwrap(
            ScreenSnapshotTestCase.asStored(drawing(block: CGRect(x: 0, y: 0, width: 200, height: 50)))
        )
        XCTAssertNotNil(harness.diff(reference, changed))
    }
}
