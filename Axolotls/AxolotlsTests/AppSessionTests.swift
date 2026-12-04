import XCTest
@testable import Axolotls

@MainActor
final class AppSessionTests: XCTestCase {

    // MARK: - Helpers

    private struct Rig {
        let session: AppSession
        let auth: MockSessionAuth
        let profiles: MockProfileListener
        let accounts: MockAccountService
        let defaults: UserDefaults
    }

    private func makeRig() -> Rig {
        let suite = "AppSessionTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }

        let auth = MockSessionAuth()
        let profiles = MockProfileListener()
        let accounts = MockAccountService()
        let session = AppSession(auth: auth, profiles: profiles, accounts: accounts, defaults: defaults)
        return Rig(session: session, auth: auth, profiles: profiles, accounts: accounts, defaults: defaults)
    }

    private func makeProfile() -> UserProfile {
        UserProfile(id: "u1", username: "anabella", displayName: "Anabella",
                    createdAt: Date(timeIntervalSince1970: 1_700_000_000),
                    notificationPreferences: .default)
    }

    /// The session applies auth and profile updates in a Task, so wait for it to land.
    private func waitUntil(timeout: TimeInterval = 2, _ condition: () -> Bool) async {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() && Date() < deadline {
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
    }

    // MARK: - Initial state

    func testStartsInLoadingStateWithNoUser() {
        let rig = makeRig()
        XCTAssertEqual(rig.session.state, .loading)
        XCTAssertNil(rig.session.userID)
        XCTAssertNil(rig.session.email)
        XCTAssertNil(rig.session.profile)
        XCTAssertTrue(rig.profiles.listenedUIDs.isEmpty)
    }

    // MARK: - Auth changes

    func testSignedOutEventClearsEverything() {
        let rig = makeRig()
        rig.session.handleAuthChange(uid: nil, email: nil)
        XCTAssertEqual(rig.session.state, .signedOut)
        XCTAssertNil(rig.session.userID)
        XCTAssertNil(rig.session.email)
        XCTAssertNil(rig.session.profile)
        XCTAssertTrue(rig.profiles.listenedUIDs.isEmpty)
        XCTAssertFalse(rig.defaults.bool(forKey: "hasEverSignedIn"))
    }

    func testSignedInEventSetsUserAndStartsProfileListener() {
        let rig = makeRig()
        rig.session.handleAuthChange(uid: "u1", email: "a@b.com")
        XCTAssertEqual(rig.session.state, .signedIn)
        XCTAssertEqual(rig.session.userID, "u1")
        XCTAssertEqual(rig.session.email, "a@b.com")
        XCTAssertEqual(rig.profiles.listenedUIDs, ["u1"])
        XCTAssertTrue(rig.defaults.bool(forKey: "hasEverSignedIn"))
    }

    func testSignInWithoutAnEmailStillWorks() {
        let rig = makeRig()
        rig.session.handleAuthChange(uid: "u1", email: nil)
        XCTAssertEqual(rig.session.state, .signedIn)
        XCTAssertNil(rig.session.email)
    }

    func testSigningOutClearsUserProfileAndStopsListening() async {
        let rig = makeRig()
        rig.session.handleAuthChange(uid: "u1", email: "a@b.com")
        rig.profiles.send(makeProfile())
        await waitUntil { rig.session.profile != nil }
        XCTAssertNotNil(rig.session.profile)

        rig.session.handleAuthChange(uid: nil, email: nil)
        XCTAssertEqual(rig.session.state, .signedOut)
        XCTAssertNil(rig.session.userID)
        XCTAssertNil(rig.session.email)
        XCTAssertNil(rig.session.profile)
        XCTAssertEqual(rig.profiles.stopCount, 1)
        XCTAssertTrue(rig.defaults.bool(forKey: "hasEverSignedIn"), "stays set so logout lands on Sign In")
    }

    func testSwitchingUsersRestartsTheProfileListener() {
        let rig = makeRig()
        rig.session.handleAuthChange(uid: "u1", email: nil)
        rig.session.handleAuthChange(uid: "u2", email: nil)
        XCTAssertEqual(rig.profiles.listenedUIDs, ["u1", "u2"])
        XCTAssertEqual(rig.profiles.stopCount, 1)
        XCTAssertEqual(rig.session.userID, "u2")
    }

    func testAuthListenerForwardsChangesToTheSession() async {
        let rig = makeRig()
        rig.auth.fire(uid: "u9", email: "x@y.com")
        await waitUntil { rig.session.state == .signedIn }
        XCTAssertEqual(rig.session.state, .signedIn)
        XCTAssertEqual(rig.session.userID, "u9")
        XCTAssertEqual(rig.session.email, "x@y.com")

        rig.auth.fire(uid: nil, email: nil)
        await waitUntil { rig.session.state == .signedOut }
        XCTAssertEqual(rig.session.state, .signedOut)
        XCTAssertNil(rig.session.userID)
    }

    // MARK: - Profile updates

    func testProfileUpdatesFlowFromTheListener() async {
        let rig = makeRig()
        rig.session.handleAuthChange(uid: "u1", email: nil)
        let profile = makeProfile()
        rig.profiles.send(profile)
        await waitUntil { rig.session.profile != nil }
        XCTAssertEqual(rig.session.profile, profile)
    }

    func testProfileBecomesNilWhenTheDocumentDisappears() async {
        let rig = makeRig()
        rig.session.handleAuthChange(uid: "u1", email: nil)
        rig.profiles.send(makeProfile())
        await waitUntil { rig.session.profile != nil }

        rig.profiles.send(nil)
        await waitUntil { rig.session.profile == nil }
        XCTAssertNil(rig.session.profile)
    }

    // MARK: - requireUserID / signOut

    func testRequireUserIDReturnsTheSignedInUser() {
        let rig = makeRig()
        rig.session.handleAuthChange(uid: "u1", email: nil)
        XCTAssertEqual(rig.session.requireUserID, "u1")
    }

    func testSignOutAsksTheAccountService() {
        let rig = makeRig()
        rig.session.signOut()
        XCTAssertEqual(rig.accounts.calls, [.signOut])
    }

    func testSignOutIgnoresServiceErrors() {
        let rig = makeRig()
        rig.accounts.errorToThrow = TestError()
        rig.session.signOut()                       // must not crash or throw
        XCTAssertEqual(rig.accounts.calls, [.signOut])
    }
}

// MARK: - Fakes for the session's Firebase dependencies

final class MockSessionAuth: SessionAuthProviding {
    private var onChange: ((String?, String?) -> Void)?

    func startObserving(_ onChange: @escaping (String?, String?) -> Void) -> () -> Void {
        self.onChange = onChange
        return {}
    }

    /// Simulates Firebase reporting a sign-in (uid) or sign-out (nil).
    func fire(uid: String?, email: String?) {
        onChange?(uid, email)
    }
}

final class MockProfileListener: ProfileListening {
    private(set) var listenedUIDs: [String] = []
    private(set) var stopCount = 0
    private var handlers: [(UserProfile?) -> Void] = []

    func listen(uid: String, onChange: @escaping (UserProfile?) -> Void) -> () -> Void {
        listenedUIDs.append(uid)
        handlers.append(onChange)
        return { [weak self] in self?.stopCount += 1 }
    }

    /// Simulates Firestore delivering a profile (or nil) to the newest listener.
    func send(_ profile: UserProfile?) {
        handlers.last?(profile)
    }
}
