//
//  GroupGalleryView.swift
//  Axolotls
//
//  Created by Lily Beerhalter on 11/8/26.
//

import SwiftUI

struct GroupGalleryView: View {
    var refreshID: Int

    @State private var viewModel: GroupGalleryViewModel
    @State private var selectedPhoto: GroupPhoto?
    private let revealAt: Date

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 3)

    init(group: Group, refreshID: Int = 0) {
        self.refreshID = refreshID
        self.revealAt = group.revealAt
        _viewModel = State(initialValue: GroupGalleryViewModel(group: group))
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .task(id: refreshID) {
                await viewModel.load()
            }
            .task {
                await viewModel.waitForReveal()
            }
            .fullScreenCover(item: $selectedPhoto) { photo in
                GroupPhotoViewer(photos: viewModel.photos, startingAt: photo, viewModel: viewModel)
            }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading && viewModel.photos.isEmpty {
            ProgressView("Loading photos...")
                .frame(maxWidth: .infinity)
        } else if viewModel.errorMessage != nil && viewModel.photos.isEmpty {
            Text("Unable to load photos")
        } else if viewModel.photos.isEmpty {
            Text(viewModel.isRevealed ? "No photos were taken in this group." : "Photos taken in this group will appear here.")
        } else {
            VStack(alignment: .leading, spacing: 8) {
                if !viewModel.isRevealed {
                    Label("Unlocks \(revealAt.formatted(date: .abbreviated, time: .shortened))",
                          systemImage: "lock.fill")
                        .font(.subheadline)
                }

                ScrollView {
                    LazyVGrid(columns: columns, spacing: 4) {
                        ForEach(viewModel.photos) { photo in
                            cell(for: photo)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func cell(for photo: GroupPhoto) -> some View {
        if viewModel.isRevealed {
            Button {
                selectedPhoto = photo
            } label: {
                thumbnail(for: photo)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("View photo")
        } else {
            thumbnail(for: photo)
                .accessibilityLabel("Hidden photo")
        }
    }

    private func thumbnail(for photo: GroupPhoto) -> some View {
        Color.white.opacity(0.15)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let id = photo.id, let image = viewModel.thumbnails[id] {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .blur(radius: viewModel.isRevealed ? 0 : 24, opaque: true)
                } else if let id = photo.id, viewModel.failedThumbnailIds.contains(id) {
                    Image(systemName: "photo")
                } else {
                    ProgressView()
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
            .task(id: photo.id) {
                await viewModel.loadThumbnail(for: photo)
            }
    }
}

/// "3 of 12" above the full-screen photo. Nil if the photo isn't in the list.
enum PhotoPosition {
    static func text(for id: String?, in photos: [GroupPhoto]) -> String? {
        guard let index = photos.firstIndex(where: { $0.id == id }) else { return nil }
        return "\(index + 1) of \(photos.count)"
    }
}

// Full-screen photos, opened by tapping one in the gallery. Swipe left or right for the
// rest of the group's photos (Part C, Version 2, from Sprint 5 user testing).
private struct GroupPhotoViewer: View {
    let photos: [GroupPhoto]
    let viewModel: GroupGalleryViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var currentID: String?

    init(photos: [GroupPhoto], startingAt photo: GroupPhoto, viewModel: GroupGalleryViewModel) {
        self.photos = photos
        self.viewModel = viewModel
        _currentID = State(initialValue: photo.id)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            TabView(selection: $currentID) {
                ForEach(photos) { photo in
                    GroupPhotoPage(photo: photo, viewModel: viewModel)
                        .tag(photo.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .overlay(alignment: .top) {
            if let position = PhotoPosition.text(for: currentID, in: photos) {
                Text(position)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.black.opacity(0.4), in: Capsule())
                    .padding(.top, 20)
                    .accessibilityLabel("Photo \(position)")
            }
        }
        .overlay(alignment: .topTrailing) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.largeTitle)
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.black, .white)
                    .padding()
            }
            .accessibilityLabel("Close")
        }
    }
}

// One photo in the viewer. Shows the thumbnail until the full image has loaded,
// and the prompt it was taken for, if any.
private struct GroupPhotoPage: View {
    let photo: GroupPhoto
    let viewModel: GroupGalleryViewModel

    @State private var fullImage: UIImage?
    @State private var didFinishLoading = false

    private var displayedImage: UIImage? {
        fullImage ?? photo.id.flatMap { viewModel.thumbnails[$0] }
    }

    var body: some View {
        ZStack {
            Color.black

            if let image = displayedImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if didFinishLoading {
                Text("Unable to load this photo")
                    .foregroundStyle(.white)
            } else {
                ProgressView()
                    .tint(.white)
            }
        }
        .overlay(alignment: .bottom) {
            if let prompt = photo.questPrompt, !prompt.isEmpty {
                Label(prompt, systemImage: "lightbulb")
                    .font(.subheadline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.black.opacity(0.5), in: Capsule())
                    .padding(.horizontal)
                    .padding(.bottom, 24)
                    .accessibilityLabel("Photo prompt: \(prompt)")
            }
        }
        .task {
            // Runs again when you swipe back to this photo: keep the image already loaded.
            if fullImage == nil, let image = await viewModel.fullImage(for: photo) {
                fullImage = image
            }
            didFinishLoading = true
        }
    }
}
