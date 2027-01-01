@testable import DistrictAI
import DistrictAuthCore
import Foundation
import XCTest

/// What the container does with a refused bearer, and how a reinstall is recognised.
///
/// ⚠️ IN THE APP SUITE BECAUSE BOTH HALVES ARE APP-SIDE WIRING: the closure `api` is
/// built with, and the `UserDefaults` ledger ``FreshInstallTokenStore`` consults. The
/// decisions themselves are tested in the package.
final class SessionCredentialWiringTests: XCTestCase {
    // MARK: - A 401 invalidates exactly the refused token

    /// ⚠️ `@MainActor` because ``AppContainer`` is, and with it its static helpers.
    @MainActor
    func testARejectedBearerMakesTheNextCallRefresh() async {
        let refresh = CountingRefreshClient()
        let coordinator = TokenRefreshCoordinator(store: InMemoryTokenStore(), refreshClient: refresh)
        let farFuture = Int64(Date().timeIntervalSince1970 * 1000) + 3_600_000
        await coordinator.adopt(
            NativeTokens(
                accessToken: "access-1",
                accessTokenExpiresAt: farFuture,
                refreshToken: "refresh-1",
                refreshTokenExpiresAt: farFuture
            ),
            deviceId: "device-test"
        )
        let rejected = AppContainer.rejected(coordinator)

        // ⛔ A LATE REPORT ABOUT SOME OTHER TOKEN MUST NOT DISCARD THE CURRENT ONE.
        await rejected("access-stale")
        let kept = await coordinator.accessToken()
        XCTAssertEqual(kept, .available("access-1"))
        let untouched = await refresh.calls
        XCTAssertEqual(untouched, 0)

        await rejected("access-1")
        _ = await coordinator.accessToken()
        let refreshed = await refresh.calls
        XCTAssertEqual(refreshed, 1, "the refused token is dropped, so the next call refreshes")
    }

    // MARK: - A fresh install owes a wipe; an update does not

    func testAFreshInstallOwesAWipeUntilSettled() throws {
        let defaults = try makeDefaults()

        let ledger = begin(defaults)

        XCTAssertTrue(ledger.owesPreviousInstallWipe)
        XCTAssertEqual(ledger.deviceId, DeviceIdentity.current(defaults: defaults))
        // ⚠️ STILL OWED ON THE NEXT LAUNCH if this one could not wipe, even though the
        // device id now exists.
        XCTAssertTrue(begin(defaults).owesPreviousInstallWipe)

        ledger.settle()
        XCTAssertFalse(begin(defaults).owesPreviousInstallWipe)
    }

    /// ⛔ AN EXISTING INSTALLATION UPDATING TO THIS BUILD OWES NOTHING. Its device id
    /// is already in defaults; treating it as fresh would sign every user out.
    func testAnExistingInstallationOwesNothing() throws {
        let defaults = try makeDefaults()
        _ = DeviceIdentity.current(defaults: defaults)

        XCTAssertFalse(begin(defaults).owesPreviousInstallWipe)
    }

    // MARK: - A phone woken before its first unlock keeps its session

    /// The same process, from the locked launch to the unlocked phone. The settings read as
    /// empty until the unlock.
    func testALockedLaunchKeepsTheSessionAndReadsItAfterTheUnlock() async throws {
        let defaults = try makeDefaults()
        let keychain = LockableKeychain()
        let base = KeychainTokenStore(accessGroup: nil, items: keychain)
        try await base.write(Self.session)
        keychain.failure = errSecInteractionNotAllowed

        let ledger = begin(defaults, keychain)
        let store = FreshInstallTokenStore(base: base, ledger: ledger)
        let whileLocked = try? await store.read()
        XCTAssertNil(whileLocked)
        XCTAssertNil(defaults.string(forKey: DeviceIdentity.defaultsKey), "an id saved here would replace the real one")

        keychain.failure = nil
        // ⚠️ STILL EMPTY: this process may keep the settings it launched with.
        let beforeTheSettings = try await store.read()
        XCTAssertEqual(beforeTheSettings, Self.session)

        defaults.set("the-real-id", forKey: DeviceIdentity.defaultsKey)
        XCTAssertEqual(ledger.deviceId, "the-real-id")
        let after = try await store.read()
        XCTAssertEqual(after, Self.session)
        XCTAssertFalse(ledger.owesPreviousInstallWipe)
    }

    /// ⛔ AN UNKNOWN KEYCHAIN ERROR IS NOT A YES, and it is not remembered as a no either: a real
    /// fresh install is still recognised by the next launch.
    func testAnUnknownKeychainErrorClearsNothingAndTheNextLaunchDecides() throws {
        let defaults = try makeDefaults()
        let keychain = LockableKeychain()
        keychain.failure = errSecNotAvailable
        XCTAssertFalse(begin(defaults, keychain).owesPreviousInstallWipe)

        keychain.failure = nil
        XCTAssertTrue(begin(defaults, keychain).owesPreviousInstallWipe)
    }

    /// ⛔ "NOT FOUND" IS NOT "LOCKED". With nothing stored the probe is written, and only the
    /// answer to that says whether the phone has been unlocked.
    func testAnEmptyKeychainIsToldApartFromALockedOne() {
        let keychain = LockableKeychain()
        XCTAssertTrue(KeychainTokenStore.canReadProtectedData(items: keychain))

        let neverProbed = LockableKeychain()
        neverProbed.failure = errSecInteractionNotAllowed
        neverProbed.loadsAnswerNotFound = true
        XCTAssertFalse(KeychainTokenStore.canReadProtectedData(items: neverProbed))

        keychain.failure = errSecInteractionNotAllowed
        XCTAssertFalse(KeychainTokenStore.canReadProtectedData(items: keychain))
    }

    /// ⛔ THE PROBE AND THE SESSION ARE READABLE AT THE SAME MOMENT, or the probe says nothing about
    /// the session. Both go through the one backend, which has one class: after the first unlock,
    /// on this device only. Neither identity names a class of its own.
    func testTheProbeIsWrittenWithTheSessionsAccessibility() async throws {
        let keychain = LockableKeychain()
        XCTAssertTrue(KeychainTokenStore.canReadProtectedData(items: keychain))
        try await KeychainTokenStore(accessGroup: nil, items: keychain).write(Self.session)
        XCTAssertEqual(keychain.savedAccounts, ["protected-data-probe", "native-session"])

        let written = SecItemKeychainBackend.attributes(for: Data())
        XCTAssertEqual(
            written[kSecAttrAccessible as String] as? String,
            kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly as String
        )
        for account in keychain.savedAccounts {
            let identity = KeychainTokenStore.itemIdentity(service: "s", accessGroup: "g", account: account)
            XCTAssertNil(identity[kSecAttrAccessible as String], account)
        }
    }

    private static let session = PersistedSession(
        refreshToken: "refresh-1",
        refreshTokenExpiresAt: 4_102_444_800_000,
        deviceId: "the-real-id"
    )

    private func begin(
        _ defaults: UserDefaults,
        _ keychain: LockableKeychain = LockableKeychain()
    ) -> UserDefaultsInstallationLedger {
        UserDefaultsInstallationLedger.begin(
            defaults: defaults,
            canReadProtectedData: { KeychainTokenStore.canReadProtectedData(items: keychain) }
        )
    }

    private func makeDefaults() throws -> UserDefaults {
        let suite = "SessionCredentialWiringTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        return defaults
    }
}

/// A ``MemoryKeychain`` that can refuse, the way a locked phone does. ⚠️ Used by one test at a time.
private final class LockableKeychain: MemoryKeychain, @unchecked Sendable {
    var failure: OSStatus?
    var loadsAnswerNotFound = false
    private(set) var savedAccounts: [String] = []

    override func load(account: String) throws -> Data? {
        if loadsAnswerNotFound {
            return nil
        }
        if let failure {
            throw KeychainTokenStoreError.status(failure)
        }
        return try super.load(account: account)
    }

    override func save(_ data: Data, account: String) throws {
        if let failure {
            throw KeychainTokenStoreError.status(failure)
        }
        try super.save(data, account: account)
        savedAccounts.append(account)
    }
}

/// A ``RefreshClient`` that counts and refuses to rotate.
private actor CountingRefreshClient: RefreshClient {
    private(set) var calls = 0

    func refresh(refreshToken _: String) async -> RefreshResult {
        calls += 1
        return .rateLimited
    }
}
