import Foundation

/// The account operations the view models use. AccountService is the real Firebase
/// implementation; tests pass in a mock so nothing touches the network.
protocol AccountServicing {
    func signUp(email: String, password: String, username: String, displayName: String) async throws -> String
    func signIn(email: String, password: String) async throws
    func signOut() throws
    func sendPasswordReset(email: String) async throws
    func updateDisplayName(uid: String, to newName: String) async throws
    func updateNotificationPreferences(uid: String, to prefs: NotificationPreferences) async throws
    func changeUsername(uid: String, from oldUsername: String, to newUsername: String) async throws
    func changePassword(currentPassword: String, newPassword: String) async throws
    func requestEmailChange(currentPassword: String, newEmail: String) async throws
    func deleteAccount(currentPassword: String) async throws
}

extension AccountService: AccountServicing {}
