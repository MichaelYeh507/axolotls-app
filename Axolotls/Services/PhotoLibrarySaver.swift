//
//  PhotoLibrarySaver.swift
//  Axolotls
//
//  Saves a group photo to the phone's Photos app.
//

import Foundation
import Photos

protocol PhotoLibrarySaving {
    /// Adds the image (JPEG/HEIC data) to the user's photo library.
    func save(imageData: Data) async throws
}

enum PhotoSaveError: Error, Equatable {
    /// The user said no to "Add to Photos", or it's turned off in Settings.
    case notAllowed
}

/// Asks for add-only access (the app can't see the rest of the library) and saves the original file.
struct PhotoLibrarySaver: PhotoLibrarySaving {
    func save(imageData: Data) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw PhotoSaveError.notAllowed
        }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetCreationRequest.forAsset().addResource(with: .photo, data: imageData, options: nil)
        }
    }
}
