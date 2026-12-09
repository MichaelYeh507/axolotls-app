import SwiftUI

// Email sign in / sign up pages, styled to match the onboarding and landing screens.
// They call AccountService directly, so they don't depend on any view model.

// MARK: - Sign in

struct EmailSignInView: View {
    @State private var email = ""
    @State private var password = ""
    @State private var isWorking = false
    @State private var errorMessage: String?
    @State private var infoMessage: String?

    private var canSignIn: Bool { !email.isEmpty && !password.isEmpty }

    var body: some View {
        ZStack {
            AppBackground()

            ScrollView {
                VStack(spacing: 16) {
                    Text("Sign In")
                        .font(AppTheme.heading(34))
                        .foregroundStyle(.white)
                        .padding(.top, 40)
                        .padding(.bottom, 16)

                    AuthField(placeholder: "Email", text: $email,
                              keyboard: .emailAddress, contentType: .emailAddress)

                    AuthField(placeholder: "Password", text: $password,
                              isSecure: true, contentType: .password)

                    if let errorMessage { AuthMessage(text: errorMessage) }
                    if let infoMessage { AuthMessage(text: infoMessage, isError: false) }

                    AuthPrimaryButton(title: "Sign In", isLoading: isWorking, isEnabled: canSignIn) {
                        Task { await signIn() }
                    }
                    .padding(.top, 8)

                    Button("Forgot password?") { Task { await resetPassword() } }
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.85))
                        .disabled(email.isEmpty)
                        .opacity(email.isEmpty ? 0.5 : 1)
                        .padding(.top, 4)
                }
                .padding(.horizontal, 40)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .tint(.white)
    }

    private func signIn() async {
        errorMessage = nil; infoMessage = nil
        let trimmed = email.trimmingCharacters(in: .whitespaces)
        if AccountService.looksLikeUsername(trimmed) {
            errorMessage = AccountService.usernameInsteadOfEmailMessage
            return
        }
        isWorking = true
        defer { isWorking = false }
        do {
            try await AccountService.shared.signIn(
                email: email.trimmingCharacters(in: .whitespaces),
                password: password
            )
            // AppSession's auth listener switches the app to signed-in.
        } catch {
            errorMessage = AccountService.friendlyMessage(for: error)
        }
    }

    private func resetPassword() async {
        errorMessage = nil; infoMessage = nil
        if AccountService.looksLikeUsername(email.trimmingCharacters(in: .whitespaces)) {
            errorMessage = "Enter the email address you signed up with to reset your password."
            return
        }
        do {
            try await AccountService.shared.sendPasswordReset(
                email: email.trimmingCharacters(in: .whitespaces)
            )
            infoMessage = "Password reset email sent."
        } catch {
            errorMessage = AccountService.friendlyMessage(for: error)
        }
    }
}

// MARK: - Sign up

struct EmailSignUpView: View {
    @State private var displayName = ""
    @State private var username = ""
    @State private var email = ""
    @State private var password = ""
    @State private var isWorking = false
    @State private var errorMessage: String?

    private var canSubmit: Bool {
        !displayName.trimmingCharacters(in: .whitespaces).isEmpty
        && !username.isEmpty && !email.isEmpty && password.count >= 6
    }

    var body: some View {
        ZStack {
            AppBackground()

            ScrollView {
                VStack(spacing: 16) {
                    Text("Sign Up")
                        .font(AppTheme.heading(34))
                        .foregroundStyle(.white)
                        .padding(.top, 40)
                        .padding(.bottom, 16)

                    AuthField(placeholder: "Display name", text: $displayName)

                    AuthField(placeholder: "Username", text: $username)
                    Text("3–20 characters. Start with a letter; use letters, numbers or underscores.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, -8)

                    AuthField(placeholder: "Email", text: $email,
                              keyboard: .emailAddress, contentType: .emailAddress)

                    AuthField(placeholder: "Password (6+ characters)", text: $password,
                              isSecure: true, contentType: .newPassword)

                    if let errorMessage { AuthMessage(text: errorMessage) }

                    AuthPrimaryButton(title: "Create Account", isLoading: isWorking, isEnabled: canSubmit) {
                        Task { await submit() }
                    }
                    .padding(.top, 8)
                }
                .padding(.horizontal, 40)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .tint(.white)
    }

    private func submit() async {
        isWorking = true; errorMessage = nil
        defer { isWorking = false }
        do {
            try await AccountService.shared.signUp(
                email: email.trimmingCharacters(in: .whitespaces),
                password: password,
                username: username,
                displayName: displayName
            )
        } catch {
            errorMessage = AccountService.friendlyMessage(for: error)
        }
    }
}

#Preview("Sign in") { NavigationStack { EmailSignInView() } }
#Preview("Sign up") { NavigationStack { EmailSignUpView() } }
