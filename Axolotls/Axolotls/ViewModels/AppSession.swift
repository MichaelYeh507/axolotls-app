import Foundation
import Combine

/// The logged-in / logged-out state everyone else relies on.
/// Inject once at the app root; read from any view with:
///     @EnvironmentObject var session: AppSession
/// Teammates use `session.userID` (B: creator/joiner, C: photographer_id, D: guesses).
@MainActor
final class AppSession: ObservableObject {
    enum State { case loading, signedOut, signedIn }

    @Published private(set) var state: State = .loading
    @Published private(set) var userID: String?
    @Published private(set) var email: String?
    @Published private(set) var profile: UserProfile?

    private let profiles: ProfileListening
    private let accounts: AccountServicing
    private let defaults: UserDefaults
    private var stopObservingAuth: (() -> Void)?
    private var stopListeningToProfile: (() -> Void)?

    /// The defaults use Firebase, so `AppSession()` works exactly as before.
    /// Tests pass fakes for all four.
    init(
        auth: SessionAuthProviding = FirebaseSessionAuth(),
        profiles: ProfileListening = FirestoreProfileListener(),
        accounts: AccountServicing = AccountService.shared,
        defaults: UserDefaults = .standard
    ) {
        self.profiles = profiles
        self.accounts = accounts
        self.defaults = defaults
        stopObservingAuth = auth.startObserving { [weak self] uid, email in
            Task { @MainActor in self?.handleAuthChange(uid: uid, email: email) }
        }
    }

    /// Internal (not private) so tests can drive it directly.
    func handleAuthChange(uid: String?, email: String?) {
        stopListeningToProfile?()
        stopListeningToProfile = nil

        guard let uid else {
            userID = nil
            self.email = nil
            profile = nil
            state = .signedOut
            return
        }

        userID = uid
        self.email = email
        state = .signedIn
        defaults.set(true, forKey: "hasEverSignedIn")   // so logging out lands on Sign In

        // Live-updates the profile so Settings and other screens always show current data.
        stopListeningToProfile = profiles.listen(uid: uid) { [weak self] profile in
            Task { @MainActor in self?.profile = profile }
        }
    }

    /// Convenience for teammates who need a non-optional ID after sign-in.
    var requireUserID: String {
        guard let userID else { fatalError("requireUserID called while signed out") }
        return userID
    }

    func signOut() {
        try? accounts.signOut()
    }
}
