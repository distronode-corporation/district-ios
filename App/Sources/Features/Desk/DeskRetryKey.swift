import Foundation

/// The idempotency key of a Desk write that has not succeeded yet.
///
/// ⛔ ONE KEY PER CONTENT, HOWEVER MANY ATTEMPTS. When a write reaches the service and its
/// answer is lost, only the same key lets the service see the next attempt as the same write.
/// ⛔ CHANGED CONTENT GETS A NEW KEY, and so does the next write after a success: a key kept
/// for them would make the service drop a different reply or ticket as a repeat.
struct DeskRetryKey<Content: Equatable> {
    private var pending: (content: Content, key: String)?

    /// The key to send `content` with: the one its last attempt used, or a new one.
    mutating func key(for content: Content) -> String {
        if let pending, pending.content == content {
            return pending.key
        }
        let key = UUID().uuidString
        pending = (content, key)
        return key
    }

    /// The write succeeded, so the next one is new even when it says the same.
    mutating func succeeded() {
        pending = nil
    }
}
