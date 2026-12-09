import Foundation

// Test doubles for the account view-model tests. They're compiled into the app target and
// the tests reach them through `@testable import Axolotls`. Only Debug builds, which the
// tests use, include them.
#if DEBUG

struct TestError: LocalizedError {
    var errorDescription: String? { "boom" }
}

/// Records every call and can be told to throw, so view models run without Firebase.
final class MockAccountService: AccountServicing {
    enum Call: Equatable {
        case signUp(email: String, username: String, displayName: String)
        case signIn(email: String)
        case signOut
        case sendPasswordReset(email: String)
        case updateDisplayName(uid: String, name: String)
        case updateNotificationPreferences(uid: String, prefs: NotificationPreferences)
        case changeUsername(uid: String, from: String, to: String)
        case changePassword(current: String, new: String)
        case requestEmailChange(current: String, newEmail: String)
        case deleteAccount(current: String)
    }

    private(set) var calls: [Call] = []
    var errorToThrow: Error?
    var signUpResult = "uid_new"

    private func record(_ call: Call) throws {
        calls.append(call)
        if let errorToThrow { throw errorToThrow }
    }

    func signUp(email: String, password: String, username: String, displayName: String) async throws -> String {
        try record(.signUp(email: email, username: username, displayName: displayName))
        return signUpResult
    }
    func signIn(email: String, password: String) async throws { try record(.signIn(email: email)) }
    func signOut() throws { try record(.signOut) }
    func sendPasswordReset(email: String) async throws { try record(.sendPasswordReset(email: email)) }
    func updateDisplayName(uid: String, to newName: String) async throws {
        try record(.updateDisplayName(uid: uid, name: newName))
    }
    func updateNotificationPreferences(uid: String, to prefs: NotificationPreferences) async throws {
        try record(.updateNotificationPreferences(uid: uid, prefs: prefs))
    }
    func changeUsername(uid: String, from oldUsername: String, to newUsername: String) async throws {
        try record(.changeUsername(uid: uid, from: oldUsername, to: newUsername))
    }
    func changePassword(currentPassword: String, newPassword: String) async throws {
        try record(.changePassword(current: currentPassword, new: newPassword))
    }
    func requestEmailChange(currentPassword: String, newEmail: String) async throws {
        try record(.requestEmailChange(current: currentPassword, newEmail: newEmail))
    }
    func deleteAccount(currentPassword: String) async throws {
        try record(.deleteAccount(current: currentPassword))
    }
}

#endif
