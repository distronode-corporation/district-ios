import Foundation

/// Every sentence the widget extension says. Generated from `l10n/widgets.toml` into
/// `Generated/WidgetCopy.swift`; this enum is empty and exists for that file to extend.
///
/// ⚠️ COMPILED INTO THE APP TOO (`project.yml`), so the app's tests read these words.
enum WidgetCopy {}

/// The language the Live Activity writes in.
///
/// ⚠️ THE BUNDLE'S OWN RESOLUTION, the rule the app and the watch keep: the extension ships
/// `en.lproj` and `fr-CA.lproj` only, so iOS resolves any French (and the per-app language
/// the person set for District AI) to `fr-CA`, and everything else to English.
enum WidgetL10n {
    enum CopyLocale: Equatable, Sendable {
        case en
        case frCA
    }

    static var copyLocale: CopyLocale {
        pinned ?? resolve(Bundle.main.preferredLocalizations + Locale.preferredLanguages)
    }

    /// The language ``withLocale(_:_:)`` pinned, or nil: the bundle's, which is always the
    /// case in the extension and the app.
    ///
    /// ⚠️ `nonisolated(unsafe)` LIKE ``WatchL10n/phoneLanguage``: set and cleared around one
    /// synchronous body, by a test.
    private nonisolated(unsafe) static var pinned: CopyLocale?

    /// `body`, with the words and the formats in `locale`. ⚠️ FOR THE APP'S TESTS, which read
    /// the widgets' French this way (#155), as DistrictCore's `L10nRuntime.withLocale` serves
    /// the app's own; nothing shipped calls it.
    static func withLocale<T>(_ locale: CopyLocale, _ body: () throws -> T) rethrows -> T {
        let previous = pinned
        pinned = locale
        defer { pinned = previous }
        return try body()
    }

    static func resolve(_ preferred: [String]) -> CopyLocale {
        guard let first = preferred.first else { return .en }
        return first.lowercased().hasPrefix("fr") ? .frCA : .en
    }

    /// The locale for system-formatted text (a time of day).
    static var locale: Locale {
        copyLocale == .frCA ? Locale(identifier: "fr_CA") : Locale(identifier: "en_CA")
    }
}
