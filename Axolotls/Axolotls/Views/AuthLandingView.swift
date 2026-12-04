import SwiftUI

/// "Sign Up" / "Sign In" page. The email button opens EmailSignUpView / EmailSignInView.
struct AuthLandingView: View {
    enum Mode {
        case signUp, signIn

        var title: String { self == .signUp ? "Sign Up" : "Sign In" }
        var verb: String { self == .signUp ? "Sign up" : "Sign in" }
        var switchPrompt: String { self == .signUp ? "Already have an account? Sign in" : "New here? Sign up" }
    }

    @State private var mode: Mode

    init(startingMode: Mode = .signUp) {
        _mode = State(initialValue: startingMode)
    }

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 22) {
                Spacer()

                Text(mode.title)
                    .font(AppTheme.heading(34))
                    .foregroundStyle(.white)
                    .padding(.bottom, 24)

                NavigationLink {
                    if mode == .signUp { EmailSignUpView() } else { EmailSignInView() }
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
