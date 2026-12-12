import Foundation

/// The process's SYSTEM time zone set for a test, and put back after it (#189).
///
/// ⛔ `NSTimeZone.default` IS NOT ENOUGH. Foundation's `TimeZone.current`, and the autoupdating
/// zone a `Date.FormatStyle` takes by default, are the system zone: read from the `TZ`
/// environment variable and cached until `NSTimeZone.resetSystemTimeZone()`. Setting the
/// default zone changes neither, so a snapshot harness that pinned only the default drew every
/// date in the runner's UTC, English and French alike (CI showed "2:30 PM" and "14 h 30" for
/// 14:30Z). The pin sets `TZ` and resets the cached zone, and the default with it.
enum SystemTimeZonePin {
    /// What ``pin(_:)`` replaced, for ``restore(_:)``.
    struct Saved {
        let tz: String?
        let defaultZone: TimeZone
    }

    static func pin(_ identifier: String) -> Saved {
        let saved = Saved(tz: ProcessInfo.processInfo.environment["TZ"], defaultZone: NSTimeZone.default)
        setenv("TZ", identifier, 1)
        NSTimeZone.resetSystemTimeZone()
        if let zone = TimeZone(identifier: identifier) {
            NSTimeZone.default = zone
        }
        return saved
    }

    static func restore(_ saved: Saved) {
        if let tz = saved.tz {
            setenv("TZ", tz, 1)
        } else {
            unsetenv("TZ")
        }
        NSTimeZone.resetSystemTimeZone()
        NSTimeZone.default = saved.defaultZone
    }
}
