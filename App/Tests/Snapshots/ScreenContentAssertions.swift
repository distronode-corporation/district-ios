@testable import DistrictAI
import DistrictL10n
import SwiftUI
import XCTest

/// For the screens CI cannot draw the same way twice: assert what VoiceOver reads instead of an image.
///
/// ⚠️ CI's macos-26 runner once drew the setup wizard's callers, calls and go-live steps as an
/// empty frame (run 45871312893). Since the harness detaches each window from the scene they draw
/// fully, but not stably: inside the harness's own `NavigationStack` the wizard's stack places its
/// content 16 points higher in some runs than in others (#161; PR #196's two runs drew the calls
/// step both ways on the same commit). Until the harness stops wrapping screens that bring their
/// own stack, these screens are checked by the words and controls they put in the accessibility
/// tree (``HostedAccessibility``), in English and French, over the same recorded responses.
extension ScreenSnapshotTestCase {
    /// Builds the screen `make` returns over a container answering `replies`, then fails unless
    /// every string `expected` gives for the language is part of some element's label.
    func assertScreenContent(
        _ replies: [String: FixtureTransport.Reply] = [:],
        locales: [L10nLocale] = [.en, .frCA],
        expected: (L10nLocale) -> [String],
        file: StaticString = #filePath,
        line: UInt = #line,
        screen make: @escaping (AppContainer) -> some View
    ) async throws {
        for locale in locales {
            L10nRuntime.locale = locale
            let container = try await container(FixtureTransport(replies))
            let screen = try HostedAccessibility(NavigationStack { make(container) })
            let wanted = expected(locale)
            var labels: [String] = []
            for _ in 0 ..< 250 {
                labels = screen.elements().map(\.label)
                if wanted.allSatisfy({ word in labels.contains { $0.contains(word) } }) {
                    break
                }
                try? await Task.sleep(for: .milliseconds(20))
            }
            for word in wanted where !labels.contains(where: { $0.contains(word) }) {
                XCTFail("\(locale): '\(word)' is not on screen; read: \(labels)", file: file, line: line)
            }
            screen.close()
        }
    }
}
