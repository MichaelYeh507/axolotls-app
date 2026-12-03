import SwiftUI

/// Shown the first time the app is opened. "Get Started" marks it as seen
/// and SignedOutFlowView moves on to the sign up / sign in page.
struct OnboardingView: View {
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false

    var body: some View {
        ZStack {
            AppBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    step(
                        title: "Step 1",
                        text: "Take photos in your group based on given prompts",
                        locked: true
                    )

                    step(
                        title: "Step 2",
                        text: "View all of your photos after your event!",
                        locked: false
                    )

                    Button {
                        withAnimation { hasSeenOnboarding = true }
                    } label: {
                        Text("Get Started")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .background(AppTheme.salmon, in: RoundedRectangle(cornerRadius: 14))
                    }
                    .padding(.top, 8)
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 40)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private func step(title: String, text: String, locked: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(AppTheme.heading(30))
                .foregroundStyle(.white)

            Text(text)
                .font(.system(size: 17))
                .foregroundStyle(.white.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 14) {
                OnboardingPhotoCard(assetName: "onboarding_photo_1", tint: .gray, locked: locked)
                OnboardingPhotoCard(assetName: "onboarding_photo_2", tint: .brown, locked: locked)
            }
            .frame(maxWidth: 260)
            .frame(maxWidth: .infinity)     // center the pair
            .padding(.top, 6)
        }
    }
}

/// One photo tile. Uses the image from Assets if it exists, otherwise a gradient placeholder.
/// Locked tiles are blurred with a padlock, like the Figma.
private struct OnboardingPhotoCard: View {
    let assetName: String
    let tint: Color
    var locked: Bool

    var body: some View {
        Color.clear
            .aspectRatio(0.62, contentMode: .fit)
            .overlay {
                photo
                    .blur(radius: locked ? 14 : 0)
                if locked {
                    Image(systemName: "lock")
                        .font(.title3)
                        .foregroundStyle(.white)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    @ViewBuilder
    private var photo: some View {
        if UIImage(named: assetName) != nil {
            Image(assetName)
                .resizable()
                .scaledToFill()
        } else {
            LinearGradient(
                colors: [tint.opacity(0.9), tint.opacity(0.45)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }
}

#Preview {
    OnboardingView()
}
