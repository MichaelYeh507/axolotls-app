import SwiftUI

/// Everything a logged-out user sees: onboarding on first launch, then sign up / sign in.
/// RootView shows this in its `.signedOut` case.
struct SignedOutFlowView: View {
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false

    var body: some View {
        SwiftUI.Group {
            if hasSeenOnboarding {
                NavigationStack { AuthLandingView() }
            } else {
                OnboardingView()
            }
        }
        .animation(.easeInOut, value: hasSeenOnboarding)
    }
}
