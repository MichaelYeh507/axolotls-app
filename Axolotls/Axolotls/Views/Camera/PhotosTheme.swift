//
//  PhotosTheme.swift
//  Axolotls
//
//  Part C (Photos). The shared AppTheme colors under the names the camera, reveal
//  and game screens use, plus the Camera screen's own background.
//

import SwiftUI

enum PhotosTheme {
    static let darkPurple = AppTheme.darkPurple
    static let mediumPurple = AppTheme.mediumPurple
    static let coral = AppTheme.coral

    /// Coral glow at the top fading into purple, as behind the Figma Camera screen.
    static let cameraBackground = LinearGradient(
        colors: [coral, mediumPurple, darkPurple],
        startPoint: .top,
        endPoint: .bottom
    )
}
