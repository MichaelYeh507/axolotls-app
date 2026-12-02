import SwiftUI

/// Shared colors, heading font and background so every screen matches the Figma look.
enum AppTheme {
    static let darkPurple   = Color(red: 0.2196, green: 0.1568, blue: 0.3058)
    static let mediumPurple = Color(red: 0.4117, green: 0.2941, blue: 0.5764)
    static let blush        = Color(red: 0.62,   green: 0.38,   blue: 0.40)
    static let salmon       = Color(red: 0.9412, green: 0.6039, blue: 0.5098)

    /// Handwritten-style heading ("Step 1", "Sign Up").
    /// To use the exact Figma font, add it to the project and return `.custom("FontName", size: size)`.
    static func heading(_ size: CGFloat) -> Font {
        .system(size: size, weight: .bold, design: .rounded).italic()
    }
}

/// Purple gradient with the warm glow in the top-right corner.
struct AppBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [AppTheme.darkPurple, AppTheme.mediumPurple],
                startPoint: .top,
                endPoint: .bottomLeading
            )
            RadialGradient(
                colors: [AppTheme.blush.opacity(0.6), .clear],
                center: .topTrailing,
                startRadius: 0,
                endRadius: 340
            )
        }
        .ignoresSafeArea()
    }
}
