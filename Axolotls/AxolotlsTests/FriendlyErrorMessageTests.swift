//
//  FriendlyErrorMessageTests.swift
//  AxolotlsTests
//
//  Firebase's sign-in errors ("The email address is badly formatted.") are reworded
//  into plain English, and a username typed into the email box is caught before sign-in.
//

import Foundation
import FirebaseAuth
import Testing
@testable import Axolotls

private func firebaseError(_ code: AuthErrorCode) -> NSError {
    NSError(domain: AuthErrorDomain, code: code.rawValue,
            userInfo: [NSLocalizedDescriptionKey: "Firebase's technical message"])
}

struct FriendlyErrorMessageTests {

    // MARK: - looksLikeUsername

    @Test(arguments: ["lily", "lily_b", "user123"])
    func textWithoutAtSignLooksLikeAUsername(_ text: String) {
        #expect(AccountService.looksLikeUsername(text))
    }

    @Test(arguments: ["", "lily@example.com", "a@b"])
    func emailsAndEmptyTextDoNotLookLikeAUsername(_ text: String) {
        #expect(!AccountService.looksLikeUsername(text))
    }

    // MARK: - friendlyMessage: each Firebase error gets its own wording

    @Test(arguments: [
        (AuthErrorCode.invalidEmail, "That doesn't look like an email address. Check for typos, like a missing \"@\" or \".com\"."),
        (.wrongPassword, "That email and password don't match. Check them and try again."),
        (.invalidCredential, "That email and password don't match. Check them and try again."),
        (.userNotFound, "That email and password don't match. Check them and try again."),
        (.emailAlreadyInUse, "There's already an account with that email. Try signing in instead."),
        (.weakPassword, "That password is too weak. Use at least 6 characters."),
        (.userDisabled, "This account has been turned off. Contact support for help."),
        (.tooManyRequests, "Too many tries. Wait a few minutes and try again."),
        (.networkError, "Couldn't connect. Check your internet connection and try again."),
        (.requiresRecentLogin, "For your security, please sign out and sign back in, then try again."),
        (.missingEmail, "Please enter your email address."),
    ])
    func firebaseErrorsAreReworded(_ code: AuthErrorCode, _ expected: String) {
        #expect(AccountService.friendlyMessage(for: firebaseError(code)) == expected)
    }

    @Test func otherFirebaseErrorsGetAGenericMessage() {
        #expect(AccountService.friendlyMessage(for: firebaseError(.internalError))
                == "Something went wrong. Please try again.")
    }

    @Test func unknownFirebaseCodeKeepsItsOriginalMessage() {
        let error = NSError(domain: AuthErrorDomain, code: -987_654,
                            userInfo: [NSLocalizedDescriptionKey: "original"])
        #expect(AccountService.friendlyMessage(for: error) == "original")
    }

    // MARK: - friendlyMessage: non-Firebase errors are left alone

    @Test func ourOwnAccountErrorsPassThrough() {
        #expect(AccountService.friendlyMessage(for: AccountError.usernameTaken) == "That username is already taken.")
        #expect(AccountService.friendlyMessage(for: AccountError.notSignedIn) == "You need to be signed in to do that.")
    }

    @Test func errorsFromOtherDomainsPassThrough() {
        let error = NSError(domain: "FIRFirestoreErrorDomain", code: 7,
                            userInfo: [NSLocalizedDescriptionKey: "Missing or insufficient permissions."])
        #expect(AccountService.friendlyMessage(for: error) == "Missing or insufficient permissions.")
    }
}

// MARK: - Screens use the friendly wording

@MainActor
struct FriendlyErrorMessageScreenTests {

    @Test func signInWithUsernameShowsHelpAndSkipsFirebase() async {
        let mock = MockAccountService()
        let vm = SignInViewModel(service: mock)
        vm.email = "  lily_b  "; vm.password = "pw"

        await vm.signIn()

        #expect(vm.errorMessage == AccountService.usernameInsteadOfEmailMessage)
        #expect(mock.calls.isEmpty)
        #expect(!vm.isWorking)
    }

    @Test func signInShowsFriendlyFirebaseError() async {
        let mock = MockAccountService()
        mock.errorToThrow = firebaseError(.wrongPassword)
        let vm = SignInViewModel(service: mock)
        vm.email = "a@b.com"; vm.password = "wrong"

        await vm.signIn()

        #expect(vm.errorMessage == "That email and password don't match. Check them and try again.")
    }

    @Test func resetPasswordShowsFriendlyFirebaseError() async {
        let mock = MockAccountService()
        mock.errorToThrow = firebaseError(.invalidEmail)
        let vm = SignInViewModel(service: mock)
        vm.email = "a@b"

        await vm.resetPassword()

        #expect(vm.errorMessage?.hasPrefix("That doesn't look like an email address.") == true)
        #expect(vm.infoMessage == nil)
    }

    @Test func signUpShowsFriendlyFirebaseError() async {
        let mock = MockAccountService()
        mock.errorToThrow = firebaseError(.emailAlreadyInUse)
        let vm = SignUpViewModel(service: mock)
        vm.displayName = "Lily"; vm.username = "lily_b"; vm.email = "a@b.com"; vm.password = "secret1"

        await vm.submit()

        #expect(vm.errorMessage == "There's already an account with that email. Try signing in instead.")
    }
}
