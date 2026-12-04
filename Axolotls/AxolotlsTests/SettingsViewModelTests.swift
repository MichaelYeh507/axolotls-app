import XCTest
@testable import Axolotls

@MainActor
final class SettingsViewModelTests: XCTestCase {

    // MARK: - Helpers

    private func makeSUT(error: Error? = nil) -> (SettingsViewModel, MockAccountService) {
        let mock = MockAccountService()
        mock.errorToThrow = error
        return (SettingsViewModel(service: mock), mock)
    }

    private func makeProfile(username: String = "anabella", displayName: String = "Anabella",
                             groupInvites: Bool = true, photos: Bool = true, quests: Bool = true) -> UserProfile {
        UserProfile(
            id: "u1", username: username, displayName: displayName,
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            notificationPreferences: NotificationPreferences(
                groupInviteNotificationsEnabled: groupInvites,
                photosAvailableNotificationsEnabled: photos,
                questNotificationsEnabled: quests
            )
        )
    }

    // MARK: - Initial state and messages

    func testInitialState() {
        let (vm, _) = makeSUT()
        XCTAssertEqual(vm.displayName, "")
        XCTAssertEqual(vm.username, "")
        XCTAssertEqual(vm.currentPassword, "")
        XCTAssertEqual(vm.newEmail, "")
        XCTAssertEqual(vm.newPassword, "")
        XCTAssertFalse(vm.isWorking)
        XCTAssertFalse(vm.isLoading)
        XCTAssertNil(vm.errorMessage)
        XCTAssertNil(vm.message)
        XCTAssertFalse(vm.didDeleteAccount)
        XCTAssertFalse(vm.isError)
        XCTAssertTrue(vm.prefs.groupInviteNotificationsEnabled)
        XCTAssertTrue(vm.prefs.photosAvailableNotificationsEnabled)
        XCTAssertTrue(vm.prefs.questNotificationsEnabled)
    }

    func testClearErrorAndClearMessage() {
        let (vm, _) = makeSUT()
        vm.errorMessage = "bad"
        vm.message = "ok"
        XCTAssertTrue(vm.isError)
        vm.clearError()
        vm.clearMessage()
        XCTAssertNil(vm.errorMessage)
        XCTAssertNil(vm.message)
        XCTAssertFalse(vm.isError)
    }

    // MARK: - load

    func testLoadCopiesProfileIntoForm() {
        let (vm, _) = makeSUT()
        vm.load(from: makeProfile(username: "ana", displayName: "Ana",
                                  groupInvites: false, photos: true, quests: false))
        XCTAssertEqual(vm.displayName, "Ana")
        XCTAssertEqual(vm.username, "ana")
        XCTAssertFalse(vm.prefs.groupInviteNotificationsEnabled)
        XCTAssertTrue(vm.prefs.photosAvailableNotificationsEnabled)
        XCTAssertFalse(vm.prefs.questNotificationsEnabled)
    }

    func testLoadIgnoresNilAndWrongTypes() {
        let (vm, _) = makeSUT()
        vm.displayName = "Keep"
        vm.load(from: nil)
        vm.load(from: "not a profile")
        XCTAssertEqual(vm.displayName, "Keep")
    }

    func testLoadOnlyHappensOnce() {
        let (vm, _) = makeSUT()
        vm.load(from: makeProfile(displayName: "First"))
        vm.prefs.questNotificationsEnabled = false
        vm.load(from: makeProfile(displayName: "Second", quests: true))
        XCTAssertEqual(vm.displayName, "First")
        XCTAssertFalse(vm.prefs.questNotificationsEnabled)
    }

    // MARK: - profileChanged / prefsChanged

    func testProfileChangedIsTrueWithoutAProfile() {
        let (vm, _) = makeSUT()
        XCTAssertTrue(vm.profileChanged(from: nil))
    }

    func testProfileChangedDetection() {
        let (vm, _) = makeSUT()
        let profile = makeProfile()
        vm.load(from: profile)
        XCTAssertFalse(vm.profileChanged(from: profile))

        vm.username = "  ANABELLA "            // same after normalizing
        XCTAssertFalse(vm.profileChanged(from: profile))

        vm.username = "different"
        XCTAssertTrue(vm.profileChanged(from: profile))

        vm.username = "anabella"
        vm.displayName = "Someone Else"
        XCTAssertTrue(vm.profileChanged(from: profile))
    }

    func testPrefsChangedIsTrueWithoutAProfile() {
        let (vm, _) = makeSUT()
        XCTAssertTrue(vm.prefsChanged(from: nil))
    }

    func testPrefsChangedDetectsEachToggle() {
        let profile = makeProfile()

        let (a, _) = makeSUT(); a.load(from: profile)
        XCTAssertFalse(a.prefsChanged(from: profile))

        let (b, _) = makeSUT(); b.load(from: profile)
        b.prefs.groupInviteNotificationsEnabled = false
        XCTAssertTrue(b.prefsChanged(from: profile))

        let (c, _) = makeSUT(); c.load(from: profile)
        c.prefs.photosAvailableNotificationsEnabled = false
        XCTAssertTrue(c.prefsChanged(from: profile))

        let (d, _) = makeSUT(); d.load(from: profile)
        d.prefs.questNotificationsEnabled = false
        XCTAssertTrue(d.prefsChanged(from: profile))
    }

    // MARK: - saveProfile

    func testSaveProfileWithoutLoadedProfileShowsError() async {
        let (vm, mock) = makeSUT()
        await vm.saveProfile(uid: "u1", profile: nil)
        XCTAssertEqual(vm.errorMessage, "Your profile hasn't loaded yet. Please try again.")
        XCTAssertTrue(mock.calls.isEmpty)
        XCTAssertFalse(vm.isWorking)
    }

    func testSaveProfileRejectsEmptyDisplayName() async {
        let (vm, mock) = makeSUT()
        let profile = makeProfile()
        vm.load(from: profile)
        vm.displayName = "   "
        await vm.saveProfile(uid: "u1", profile: profile)
        XCTAssertEqual(vm.errorMessage, "Display name can't be empty.")
        XCTAssertTrue(mock.calls.isEmpty)
    }

    func testSaveProfileUpdatesOnlyDisplayNameWhenOnlyThatChanged() async {
        let (vm, mock) = makeSUT()
        let profile = makeProfile()
        vm.load(from: profile)
        vm.displayName = "  New Name "
        await vm.saveProfile(uid: "u1", profile: profile)
        XCTAssertEqual(mock.calls, [.updateDisplayName(uid: "u1", name: "New Name")])
        XCTAssertEqual(vm.message, "Profile saved.")
        XCTAssertNil(vm.errorMessage)
    }

    func testSaveProfileChangesOnlyUsernameWhenOnlyThatChanged() async {
        let (vm, mock) = makeSUT()
        let profile = makeProfile()
        vm.load(from: profile)
        vm.username = "newname"
        await vm.saveProfile(uid: "u1", profile: profile)
        XCTAssertEqual(mock.calls, [.changeUsername(uid: "u1", from: "anabella", to: "newname")])
        XCTAssertEqual(vm.message, "Profile saved.")
    }

    func testSaveProfileUpdatesBothWhenBothChanged() async {
        let (vm, mock) = makeSUT()
        let profile = makeProfile()
        vm.load(from: profile)
        vm.displayName = "New"; vm.username = "newname"
        await vm.saveProfile(uid: "u1", profile: profile)
        XCTAssertEqual(mock.calls, [
            .updateDisplayName(uid: "u1", name: "New"),
            .changeUsername(uid: "u1", from: "anabella", to: "newname")
        ])
    }

    func testSaveProfileWithNoChangesDoesNotCallService() async {
        let (vm, mock) = makeSUT()
        let profile = makeProfile()
        vm.load(from: profile)
        await vm.saveProfile(uid: "u1", profile: profile)
        XCTAssertTrue(mock.calls.isEmpty)
        XCTAssertEqual(vm.message, "Profile saved.")
    }

    func testSaveProfileFailureShowsErrorAndNoSuccessMessage() async {
        let (vm, _) = makeSUT(error: AccountError.usernameTaken)
        let profile = makeProfile()
        vm.load(from: profile)
        vm.username = "taken"
        await vm.saveProfile(uid: "u1", profile: profile)
        XCTAssertEqual(vm.errorMessage, "That username is already taken.")
        XCTAssertNil(vm.message)
        XCTAssertFalse(vm.isWorking)
    }

    // MARK: - Notification preferences

    func testAutoSaveDoesNothingWhenTogglesMatchSavedValues() async {
        let (vm, mock) = makeSUT()
        vm.load(from: makeProfile(groupInvites: false))
        await vm.autoSavePreferences(uid: "u1")
        XCTAssertTrue(mock.calls.isEmpty)
        XCTAssertNil(vm.message)
    }

    func testAutoSaveSavesChangedTogglesOnce() async {
        let (vm, mock) = makeSUT()
        vm.load(from: makeProfile())
        vm.prefs.questNotificationsEnabled = false
        await vm.autoSavePreferences(uid: "u1")

        let expected = NotificationPreferences(groupInviteNotificationsEnabled: true,
                                               photosAvailableNotificationsEnabled: true,
                                               questNotificationsEnabled: false)
        XCTAssertEqual(mock.calls, [.updateNotificationPreferences(uid: "u1", prefs: expected)])
        XCTAssertEqual(vm.message, "Preferences saved.")

        await vm.autoSavePreferences(uid: "u1")       // already saved, so no second write
        XCTAssertEqual(mock.calls.count, 1)
    }

    func testFailedPreferenceSaveRevertsTheSwitches() async {
        let (vm, _) = makeSUT(error: TestError())
        vm.load(from: makeProfile())
        vm.prefs.questNotificationsEnabled = false
        await vm.autoSavePreferences(uid: "u1")
        XCTAssertTrue(vm.prefs.questNotificationsEnabled)       // back to the saved value
        XCTAssertEqual(vm.errorMessage, "boom")
        XCTAssertNil(vm.message)
        XCTAssertFalse(vm.isWorking)
    }

    func testSavePreferencesDirectly() async {
        let (vm, mock) = makeSUT()
        vm.prefs.photosAvailableNotificationsEnabled = false
        await vm.savePreferences(uid: "u1")
        XCTAssertEqual(mock.calls.count, 1)
        XCTAssertEqual(vm.message, "Preferences saved.")
    }

    // MARK: - Change email

    func testChangeEmailRequiresNewEmailAndPassword() async {
        let (vm, mock) = makeSUT()
        await vm.changeEmail()
        XCTAssertEqual(vm.errorMessage, "Please enter your new email and current password.")
        vm.newEmail = "new@x.com"                               // still missing the password
        await vm.changeEmail()
        XCTAssertEqual(vm.errorMessage, "Please enter your new email and current password.")
        XCTAssertTrue(mock.calls.isEmpty)
        XCTAssertFalse(vm.isWorking)
    }

    func testChangeEmailSuccessTrimsAndClearsField() async {
        let (vm, mock) = makeSUT()
        vm.newEmail = " new@x.com "; vm.currentPassword = "pw"
        await vm.changeEmail()
        XCTAssertEqual(mock.calls, [.requestEmailChange(current: "pw", newEmail: "new@x.com")])
        XCTAssertEqual(vm.newEmail, "")
        XCTAssertEqual(vm.message, "Check your new inbox for a verification link to finish the change.")
        XCTAssertNil(vm.errorMessage)
    }

    func testChangeEmailFailureShowsError() async {
        let (vm, _) = makeSUT(error: TestError())
        vm.newEmail = "new@x.com"; vm.currentPassword = "pw"
        await vm.changeEmail()
        XCTAssertEqual(vm.errorMessage, "boom")
        XCTAssertNil(vm.message)
        XCTAssertEqual(vm.newEmail, "new@x.com")                // kept so the user can retry
    }

    // MARK: - Change password

    func testChangePasswordRejectsShortNewPassword() async {
        let (vm, mock) = makeSUT()
        vm.currentPassword = "old"
        await vm.changePassword()                               // empty
        XCTAssertEqual(vm.errorMessage, "Your new password must contain at least 6 characters.")
        vm.newPassword = "12345"                                // too short
        await vm.changePassword()
        XCTAssertEqual(vm.errorMessage, "Your new password must contain at least 6 characters.")
        XCTAssertTrue(mock.calls.isEmpty)
    }

    func testChangePasswordRequiresCurrentPassword() async {
        let (vm, mock) = makeSUT()
        vm.newPassword = "123456"
        await vm.changePassword()
        XCTAssertEqual(vm.errorMessage, "Please enter your current password.")
        XCTAssertTrue(mock.calls.isEmpty)
    }

    func testChangePasswordSuccessClearsBothFields() async {
        let (vm, mock) = makeSUT()
        vm.currentPassword = "old"; vm.newPassword = "newpass"
        await vm.changePassword()
        XCTAssertEqual(mock.calls, [.changePassword(current: "old", new: "newpass")])
        XCTAssertEqual(vm.currentPassword, "")
        XCTAssertEqual(vm.newPassword, "")
        XCTAssertEqual(vm.message, "Password updated.")
    }

    func testChangePasswordFailureKeepsFields() async {
        let (vm, _) = makeSUT(error: TestError())
        vm.currentPassword = "old"; vm.newPassword = "newpass"
        await vm.changePassword()
        XCTAssertEqual(vm.errorMessage, "boom")
        XCTAssertEqual(vm.currentPassword, "old")
        XCTAssertEqual(vm.newPassword, "newpass")
    }

    func testNewActionReplacesPreviousMessages() async {
        let (vm, _) = makeSUT()
        vm.message = "Saved"
        await vm.changePassword()                               // fails validation
        XCTAssertNil(vm.message)
        XCTAssertNotNil(vm.errorMessage)
    }

    // MARK: - Delete account

    func testDeleteAccountRequiresPassword() async {
        let (vm, mock) = makeSUT()
        await vm.deleteAccount(session: AppSession())
        XCTAssertEqual(vm.errorMessage, "Please enter your current password to delete your account.")
        XCTAssertFalse(vm.didDeleteAccount)
        XCTAssertTrue(mock.calls.isEmpty)
    }

    func testDeleteAccountSuccess() async {
        let (vm, mock) = makeSUT()
        vm.currentPassword = "pw"
        await vm.deleteAccount(session: AppSession())
        XCTAssertEqual(mock.calls, [.deleteAccount(current: "pw")])
        XCTAssertTrue(vm.didDeleteAccount)
        XCTAssertNil(vm.errorMessage)
        XCTAssertFalse(vm.isWorking)
    }

    func testDeleteAccountFailure() async {
        let (vm, _) = makeSUT(error: TestError())
        vm.currentPassword = "pw"
        await vm.deleteAccount(session: AppSession())
        XCTAssertEqual(vm.errorMessage, "boom")
        XCTAssertFalse(vm.didDeleteAccount)
    }

    // MARK: - Sign out

    func testSignOutCallsService() {
        let (vm, mock) = makeSUT()
        vm.signOut(session: AppSession())
        XCTAssertEqual(mock.calls, [.signOut])
        XCTAssertNil(vm.errorMessage)
    }

    func testSignOutFailureShowsError() {
        let (vm, _) = makeSUT(error: TestError())
        vm.signOut(session: AppSession())
        XCTAssertEqual(vm.errorMessage, "boom")
    }
}
