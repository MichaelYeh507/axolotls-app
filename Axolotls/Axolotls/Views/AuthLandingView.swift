import SwiftUI

/// "Sign Up" / "Sign In" page: Google, Apple, or email.
/// The email button opens the existing SignUpView / SignInView forms.
struct AuthLandingView: View {
    enum Mode {
        case signUp, signIn

        var title: String { self == .signUp ? "Sign Up" : "Sign In" }
        var verb: String { self == .signUp ? "Sign up" : "Sign in" }
        var switchPrompt: String { self == .signUp ? "Already have an account? Sign in" : "New here? Sign up" }
    }

    @State private var mode: Mode = .signUp
    @State private var notice: String?

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 22) {
                Spacer()

                Text(mode.title)
                    .font(AppTheme.heading(34))
                    .foregroundStyle(.white)
                    .padding(.bottom, 24)

                // Google
                Button {
                    // TODO: connect Google sign-in (needs the GoogleSignIn package).
                    notice = "Google sign-in isn't set up yet. Use email for now."
                } label: {
                    AuthButtonLabel(
                        title: "\(mode.verb) with Google",
                        background: Color(white: 0.99),
                        foreground: .black
                    ) {
                        if UIImage(named: "google_logo") != nil {
                            Image("google_logo").resizable().scaledToFit()
                        } else {
                            Text("G").font(.system(size: 20, weight: .bold)).foregroundStyle(.blue)
                        }
                    }
                }

                // Apple
                Button {
                    // TODO: connect Sign in with Apple (needs the capability + Firebase OAuth credential).
                    notice = "Apple sign-in isn't set up yet. Use email for now."
                } label: {
                    AuthButtonLabel(
                        title: "\(mode.verb) with Apple",
                        background: .black,
                        foreground: .white
                    ) {
                        Image(systemName: "apple.logo")
                    }
                }

                // Email -> existing forms
                NavigationLink {
                    if mode == .signUp { SignUpView() } else { SignInView() }
                } label: {
                    AuthButtonLabel(
                        title: "\(mode.verb) with email",
                        background: AppTheme.salmon,
                        foreground: .black
                    ) {
                        Image(systemName: "envelope")
                    }
                }

                Spacer()

                Button {
                    withAnimation { mode = (mode == .signUp ? .signIn : .signUp) }
                } label: {
                    Text(mode.switchPrompt)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.85))
                }
                .padding(.bottom, 24)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 40)
        }
        .toolbar(.hidden, for: .navigationBar)
        .alert(
            "Coming soon",
            isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(notice ?? "")
        }
    }
}

/// Rounded button face: icon + title.
private struct AuthButtonLabel<Icon: View>: View {
    let title: String
    let background: Color
    let foreground: Color
    let icon: Icon

    init(title: String, background: Color, foreground: Color, @ViewBuilder icon: () -> Icon) {
        self.title = title
        self.background = background
        self.foreground = foreground
        self.icon = icon()
    }

    var body: some View {
        HStack(spacing: 10) {
            icon.frame(width: 22, height: 22)
            Text(title).font(.system(size: 17, weight: .semibold))
        }
        .foregroundStyle(foreground)
        .frame(maxWidth: .infinity, minHeight: 50)
        .background(background, in: RoundedRectangle(cornerRadius: 10))
    }
}

#Preview {
    NavigationStack { AuthLandingView() }
}
