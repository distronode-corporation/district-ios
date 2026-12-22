import Foundation

/// The idempotency keys of Desk writes that have not succeeded yet.
///
/// ⛔ ONE KEY PER CONTENT, HOWEVER MANY ATTEMPTS. When a write reaches the service and its
/// answer is lost, only the same key lets the service see the next attempt as the same write.
/// Every failed content keeps its own key, so going back to an earlier text is still a retry.
/// ⛔ CHANGED CONTENT GETS A NEW KEY, and so does the next write after a success: a key kept
/// for them would make the service drop a different reply or ticket as a repeat.
struct DeskRetryKey<Content: Hashable> {
    private var pending: [Content: String] = [:]

    /// The key to send `content` with: the one its earlier attempts used, or a new one.
    ///
    /// ⛔ LOWERCASED, as the support form's key is: `uuidString` is uppercase.
    mutating func key(for content: Content) -> String {
        if let key = pending[content] {
            return key
        }
        let key = UUID().uuidString.lowercased()
        pending[content] = key
        return key
    }

    /// A write succeeded or its form was closed, so the next one is new even when it says
    /// the same.
    mutating func reset() {
        pending = [:]
    }
}
