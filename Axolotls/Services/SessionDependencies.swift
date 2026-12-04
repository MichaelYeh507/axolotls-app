import Foundation
import FirebaseAuth
import FirebaseFirestore

// What AppSession needs from Firebase, behind small protocols so tests can fake them.
// The two Firebase implementations below are thin wrappers and are the only code that
// touches the Auth / Firestore SDKs for the session.

/// Reports who is signed in, now and whenever it changes.
protocol SessionAuthProviding {
    /// `onChange(uid, email)` is called with the current user (nil when signed out) and on every change.
    /// Returns a closure that stops listening.
    func startObserving(_ onChange: @escaping (_ uid: String?, _ email: String?) -> Void) -> () -> Void
}

/// Live-updates one user's profile document.
protocol ProfileListening {
    /// `onChange` receives the decoded profile (nil if the document is missing or can't be decoded).
    /// Returns a closure that stops listening.
    func listen(uid: String, onChange: @escaping (UserProfile?) -> Void) -> () -> Void
}

// MARK: - Firebase implementations

struct FirebaseSessionAuth: SessionAuthProviding {
    func startObserving(_ onChange: @escaping (String?, String?) -> Void) -> () -> Void {
        let handle = Auth.auth().addStateDidChangeListener { _, user in
            onChange(user?.uid, user?.email)
        }
        return { Auth.auth().removeStateDidChangeListener(handle) }
    }
}

struct FirestoreProfileListener: ProfileListening {
    func listen(uid: String, onChange: @escaping (UserProfile?) -> Void) -> () -> Void {
        let registration = Firestore.app.collection("users").document(uid)
            .addSnapshotListener { snapshot, error in
                if let error { print("Profile listener error:", error) }
                let decoded: UserProfile? = {
                    guard let snapshot, snapshot.exists else { return nil }
                    do { return try snapshot.data(as: UserProfile.self) }
                    catch { print("Profile decode failed:", error); return nil }
                }()
                onChange(decoded)
            }
        return { registration.remove() }
    }
}
