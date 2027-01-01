import DistrictAuthCore
import Foundation
import Security

/// The production ``TokenStore``: one Keychain item for the session, one for the
/// pending-refresh marker, one for the revoke outbox.
///
/// ⛔ `kSecAttrSynchronizable = false` IS LOAD-BEARING, NOT HYGIENE, AND ITS
/// FAILURE MODE DOES NOT LOOK LIKE A KEYCHAIN PROBLEM. A synchronizable item is
/// copied to iCloud Keychain and lands on the user's other devices. Both devices
/// then hold the same refresh token, and the server's rotation is mandatory and
/// single-use: the second device to present it is indistinguishable from a thief
/// replaying a stolen credential, so `rotateNativeSession` revokes the ENTIRE
/// token family and logs `[auth] Native refresh replay detected`. The user is
/// signed out everywhere, at random, and the symptom points nowhere near this
/// line. The Android client carries the same rule.
///
/// ⛔ `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, AND THE
/// `ThisDeviceOnly` HALF IS THE SECOND HALF OF THE RULE ABOVE. It also keeps the
/// item out of an unencrypted device backup, so a restored backup cannot carry a
/// live refresh token onto a different phone.
/// ⚠️ `AfterFirstUnlock` RATHER THAN `WhenUnlocked`, WHICH DISAGREES WITH THE
/// DOC COMMENT ON ``TokenStore`` AND IS A DELIBERATE CHOICE TO REVIEW. This class
/// is read on every cold start and may be read from a push-triggered background
/// wake; `WhenUnlocked` fails those reads on a locked phone. The
/// coordinator survives that correctly — a thrown read maps to
/// ``RetryReason/storeUnavailable`` and keeps the session — but it means an alert
/// push arriving on a locked phone could not fetch anything. `AfterFirstUnlock`
/// is the narrowest class that still works after a reboot-plus-one-unlock, which
/// is the property background work needs.
///
/// ⛔ AN ACTOR, BECAUSE DISTRICTCORE 9.0.0 MAKES THE ONE-STEP CLEARS THE RULE.
/// The Keychain calls themselves are synchronous and thread-safe, and a struct was
/// `Sendable` by construction for exactly that reason; what the struct could not
/// give is what ``clear(ifHolding:)`` and ``clearRevokePending(ifHolding:)``
/// require: the compare and the delete with NOTHING between them, not even a
/// call from another task. Every member's body is synchronous, so each turn runs
/// to completion with no suspension points, and the actor's isolation is what
/// makes the one step atomic. The protocol is fully `async` and both call sites
/// hold the store as an existential, so the actor adds no suspension a caller
/// was not already awaiting.
actor KeychainTokenStore: TokenStore {
    /// `kSecAttrService` for every item this store owns.
    ///
    /// ⚠️ Changing it ORPHANS the existing item rather than migrating it: the old
    /// entry stays in the Keychain, unreadable and unreachable, and every user is
    /// silently signed out on the update that changed it.
    static let defaultService = "com.distronode.district.session"

    /// The three accounts under ``service``.
    ///
    /// ⚠️ SEPARATE ITEMS, NOT THREE FIELDS OF ONE. The marker must be durable
    /// BEFORE the refresh it protects is sent, and the session must be written
    /// AFTER the rotation succeeds — two writes at two different moments. Packing
    /// them into one blob would mean rewriting the session to set the marker.
    ///
    /// ⛔ AND THE OUTBOX HAS A HARDER REASON TO BE ITS OWN ITEM THAN THE OTHER
    /// TWO: it is the one slot ``clear()`` MUST NOT DELETE. If it were a field
    /// of the session blob, clearing the session would take it by construction,
    /// and the bug would be invisible — the wipe would look correct and the
    /// stranded credential would surface only as a session the server kept
    /// honouring for 60 days.
    private static let sessionAccount = "native-session"
    private static let pendingAccount = "native-refresh-pending"
    private static let revokeAccount = "native-revoke-pending"
    private static let probeAccount = "protected-data-probe"

    let service: String

    /// ⛔ THE APP'S PRIVATE GROUP, NAMED ON EVERY QUERY (see ``KeychainAccessGroups``). Since
    /// 3.2 the app is entitled to a second, shared group the notification service extension
    /// reads; an item written with no group lands in whichever the entitlement lists first,
    /// so the session never relies on that order. ⚠️ It is the group every item this store
    /// ever wrote already sits in, so no session moves. nil on an unsigned build: no group
    /// is named, exactly as before.
    let accessGroup: String?

    private let items: any KeychainItemBackend

    init(
        service: String = KeychainTokenStore.defaultService,
        accessGroup: String? = KeychainAccessGroups.privateGroup,
        items: (any KeychainItemBackend)? = nil
    ) {
        self.service = service
        self.accessGroup = accessGroup
        self.items = items ?? SecItemKeychainBackend(service: service, accessGroup: accessGroup)
    }

    // ── TokenStore ───────────────────────────────────────────────────────────

    func read() async throws -> PersistedSession? {
        guard let data = try items.load(account: Self.sessionAccount) else { return nil }
        let stored = try decode(data)
        return PersistedSession(
            refreshToken: stored.refreshToken,
            refreshTokenExpiresAt: stored.refreshTokenExpiresAt,
            deviceId: stored.deviceId
        )
    }

    func write(_ session: PersistedSession) async throws {
        let stored = StoredSession(
            refreshToken: session.refreshToken,
            refreshTokenExpiresAt: session.refreshTokenExpiresAt,
            deviceId: session.deviceId
        )
        let data = try JSONEncoder().encode(stored)
        try items.save(data, account: Self.sessionAccount)
    }

    /// ⛔ `revokeAccount` IS DELIBERATELY ABSENT FROM THIS METHOD, AND IT IS THE
    /// ONE LINE IN THIS FILE MOST LIKELY TO BE "TIDIED UP" INTO A BUG. The
    /// outbox names a credential the SERVER IS STILL HONOURING, and the sign-out
    /// that wrote it calls this method microseconds later — so deleting it here
    /// would erase the only record of the very token it exists to chase, which
    /// is precisely the stranding it was added to prevent. The three slots look
    /// symmetric and are not: the session and its refresh marker describe THIS
    /// session and die with it, the outbox describes a server-side row that
    /// outlives it. Same rule as `KeystoreTokenStore.wipe` on Android; see the
    /// ⛔ on ``TokenStore/clear()``.
    func clear() async throws {
        try items.delete(account: Self.sessionAccount)
        try items.delete(account: Self.pendingAccount)
    }

    /// ``clear()``, but only while the stored session is the one holding `refreshToken`.
    ///
    /// ⛔ AN UNDO OF ONE ADOPTION, NOT A WIPE OF WHATEVER IS STORED: a login can write its
    /// own session while the undo is in progress, and an unconditional clear would sign
    /// that login out at the next cold start. The compare and the delete run inside this
    /// actor with no suspension between them (every member's body is synchronous), which
    /// is the one-step atomicity ``TokenStore/clear(ifHolding:)`` demands.
    func clear(ifHolding refreshToken: String) async throws {
        guard let data = try items.load(account: Self.sessionAccount) else { return }
        let stored = try decode(data)
        guard stored.refreshToken == refreshToken else { return }
        try items.delete(account: Self.sessionAccount)
        try items.delete(account: Self.pendingAccount)
    }

    func pendingRefreshToken() async throws -> String? {
        guard let data = try items.load(account: Self.pendingAccount) else { return nil }
        guard let token = String(data: data, encoding: .utf8) else {
            throw KeychainTokenStoreError.unreadableItem
        }
        return token
    }

    func markRefreshPending(_ refreshToken: String) async throws {
        try items.save(Data(refreshToken.utf8), account: Self.pendingAccount)
    }

    func clearRefreshPending() async throws {
        try items.delete(account: Self.pendingAccount)
    }

    /// ⚠️ THE SAME ACCESSIBILITY AND SYNCHRONIZABLE ATTRIBUTES AS THE SESSION,
    /// because it holds the same kind of secret: this IS a live refresh token,
    /// just one the device has stopped using. `kSecAttrSynchronizable = false`
    /// stays load-bearing for the reason on the type — an outbox entry synced to
    /// a second device would be a second copy of a credential whose replay
    /// revokes the whole family — and both attributes come from ``query(account:)``
    /// and ``save(_:account:)``, which every account shares.
    func pendingRevokeToken() async throws -> String? {
        guard let data = try items.load(account: Self.revokeAccount) else { return nil }
        guard let token = String(data: data, encoding: .utf8) else {
            throw KeychainTokenStoreError.unreadableItem
        }
        return token
    }

    func markRevokePending(_ refreshToken: String) async throws {
        try items.save(Data(refreshToken.utf8), account: Self.revokeAccount)
    }

    func clearRevokePending() async throws {
        try items.delete(account: Self.revokeAccount)
    }

    /// Clear the outbox only while it still holds `refreshToken`.
    ///
    /// ⛔ THE ACKNOWLEDGEMENT OF ONE REVOKE, NOT A WIPE OF THE SLOT: two revokes can
    /// overlap (a launch drain and a sign-out), and the older one's acceptance can
    /// arrive after a newer token took the slot, so clearing unconditionally would drop
    /// a credential the server is still honouring. Same actor-isolation atomicity as
    /// ``clear(ifHolding:)``: no suspension inside, so compare and delete are one step.
    func clearRevokePending(ifHolding refreshToken: String) async throws {
        guard let data = try items.load(account: Self.revokeAccount) else { return }
        guard let token = String(data: data, encoding: .utf8) else {
            throw KeychainTokenStoreError.unreadableItem
        }
        guard token == refreshToken else { return }
        try items.delete(account: Self.revokeAccount)
    }

    // ── Before the first unlock ──────────────────────────────────────────────

    /// Whether data "cannot be accessed after a restart until the device has been unlocked once"
    /// can be read now.
    ///
    /// ⛔ ASKED OF AN ITEM OF ITS OWN, NOT OF THE SESSION, because "there is no such item" says
    /// nothing about the lock: with no session stored, a locked Keychain and an empty one look
    /// alike. So the probe is written when it is not there, with this store's accessibility.
    ///
    /// - It can be read, or written: yes.
    /// - `errSecInteractionNotAllowed`: no, the phone is locked and has not been unlocked yet.
    /// - ⚠️ Any other error: also no. It is not known, and the one caller
    ///   (``UserDefaultsInstallationLedger``) clears a session on a yes.
    static func canReadProtectedData(items: (any KeychainItemBackend)? = nil) -> Bool {
        let items = items ?? SecItemKeychainBackend(
            service: defaultService,
            accessGroup: KeychainAccessGroups.privateGroup
        )
        do {
            if try items.load(account: probeAccount) == nil {
                try items.save(Data("1".utf8), account: probeAccount)
            }
            return true
        } catch {
            return false
        }
    }

    // ── Keychain ─────────────────────────────────────────────────────────────

    /// The identity of one item. ⚠️ Used for reads, writes and deletes alike, so
    /// a value that differs between them would address a different item. Internal, not
    /// private, so a test can hold the access group to it. Nonisolated because it reads
    /// only the immutable `service` and ``accessGroup``, and the store is an actor.
    nonisolated func query(account: String) -> [String: Any] {
        KeychainTokenStore.itemIdentity(service: service, accessGroup: accessGroup, account: account)
    }

    /// The one builder of an item's identity, shared with ``SecItemKeychainBackend``
    /// so the store's public ``query(account:)`` and the backend's every SecItem call
    /// can never disagree about which item they address.
    static func itemIdentity(service: String, accessGroup: String?, account: String) -> [String: Any] {
        var identity: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            // ⛔ See the ⛔ on the type. Also stated on the LOOKUP, not only on
            // the write: a query that omits it would still match only
            // non-synchronizable items today, but stating it means an item that
            // somehow became synchronizable is invisible here rather than being
            // read and presented.
            kSecAttrSynchronizable as String: false,
        ]
        // ⛔ See ``accessGroup``: on the lookup too, so the shared group is never searched.
        if let accessGroup {
            identity[kSecAttrAccessGroup as String] = accessGroup
        }
        return identity
    }

    private func decode(_ data: Data) throws -> StoredSession {
        do {
            return try JSONDecoder().decode(StoredSession.self, from: data)
        } catch {
            // ⚠️ NOT re-thrown as a decode error. An item this build cannot read
            // is as unusable as a Keychain failure, and the coordinator's only
            // safe reading of a throw is "could not check" — which keeps the
            // session and retries rather than silently starting a new one.
            throw KeychainTokenStoreError.unreadableItem
        }
    }

    /// What actually goes in the item's data.
    ///
    /// ⚠️ ITS KEYS ARE STORAGE, NOT A WIRE CONTRACT. They are named after
    /// ``PersistedSession`` for readability only; nothing on the server ever sees
    /// this shape, and it is not under the contract gate.
    private struct StoredSession: Codable {
        let refreshToken: String
        let refreshTokenExpiresAt: Int64
        let deviceId: String
    }
}

/// Why a Keychain operation failed.
///
/// ⚠️ CARRIES THE `OSStatus` RATHER THAN A SENTENCE. Nothing renders this: every
/// consumer is ``TokenRefreshCoordinator``, which maps a throw to
/// ``RetryReason/storeUnavailable`` without reading it. The code exists so a
/// Sentry breadcrumb can say `-25308` — `errSecInteractionNotAllowed`, the
/// locked-device case — instead of "keychain error".
enum KeychainTokenStoreError: Error {
    case status(OSStatus)
    /// The item was present but its bytes were not what this build stores.
    case unreadableItem
}

/// The three keychain calls ``KeychainTokenStore`` makes, as a seam so the store's
/// compare-and-clear semantics can be tested where no keychain answers: an unsigned
/// build (local or CI) gets `errSecMissingEntitlement` for every `SecItem` call, which
/// is the documented behaviour the coordinator maps to "try again". The production
/// conformer below is the plumbing the store held inline before the seam.
protocol KeychainItemBackend: Sendable {
    func load(account: String) throws -> Data?
    func save(_ data: Data, account: String) throws
    func delete(account: String) throws
}

/// The production ``KeychainItemBackend``: same service, same accounts, same access
/// group and accessibility attributes as the inline plumbing it replaces, so items
/// written by earlier versions of the app are found and kept exactly as before.
struct SecItemKeychainBackend: KeychainItemBackend {
    private let service: String
    private let accessGroup: String?

    init(service: String, accessGroup: String?) {
        self.service = service
        self.accessGroup = accessGroup
    }

    private func query(account: String) -> [String: Any] {
        KeychainTokenStore.itemIdentity(service: service, accessGroup: accessGroup, account: account)
    }

    func load(account: String) throws -> Data? {
        var request = query(account: account)
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        switch status {
        case errSecSuccess:
            guard let data = result as? Data else { throw KeychainTokenStoreError.unreadableItem }
            return data
        case errSecItemNotFound:
            // ⛔ THE ONE STATUS THAT IS NOT AN ERROR. Every other failure THROWS,
            // because "the device is locked" and "there is no session" are
            // different answers and the coordinator acts on the difference: a
            // throw keeps the session, a nil signs the user out.
            return nil
        default:
            throw KeychainTokenStoreError.status(status)
        }
    }

    /// Write `data`, creating the item if it is not there yet.
    ///
    /// ⚠️ UPDATE FIRST, ADD ON `errSecItemNotFound` — deliberately NOT
    /// delete-then-add, which is the more common shape. A crash between the
    /// delete and the add would lose a refresh token that was perfectly good,
    /// costing a re-login for no reason.
    func save(_ data: Data, account: String) throws {
        let attributes = Self.attributes(for: data)
        let updated = SecItemUpdate(query(account: account) as CFDictionary, attributes as CFDictionary)
        if updated == errSecSuccess {
            return
        }
        guard updated == errSecItemNotFound else { throw KeychainTokenStoreError.status(updated) }

        var request = query(account: account)
        request.merge(attributes) { _, new in new }
        let added = SecItemAdd(request as CFDictionary, nil)
        guard added == errSecSuccess else { throw KeychainTokenStoreError.status(added) }
    }

    /// What every item is written with. ⛔ ONE CLASS FOR ALL OF THEM: the answer of
    /// ``KeychainTokenStore/canReadProtectedData(items:)`` holds for the session only because its
    /// own item has the session's class.
    static func attributes(for data: Data) -> [String: Any] {
        [
            kSecValueData as String: data,
            // Restated on every write so an item created by an earlier build
            // with a laxer class is corrected rather than inherited.
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
    }

    func delete(account: String) throws {
        let status = SecItemDelete(query(account: account) as CFDictionary)
        // Nothing to delete is a successful clear, not a failure.
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainTokenStoreError.status(status)
        }
    }
}
