import SwiftUI

/// Everything a logged-out user sees: onboarding on first launch, then sign up / sign in.
/// RootView shows this in its `.signedOut` case.
struct SignedOutFlowView: View {
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    @AppStorage("hasEverSignedIn") private var hasEverSignedIn = false   // set by AppSession

    var body: some View {
        SwiftUI.Group {
            if hasSeenOnboarding {
                NavigationStack { AuthLandingView(startingMode: hasEverSignedIn ? .signIn : .signUp) }
            } else {
                OnboardingView()
            }
        }
        .animation(.easeInOut, value: hasSeenOnboarding)
    }
}

