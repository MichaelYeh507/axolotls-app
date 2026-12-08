//
//  GroupsView.swift
//  Axolotls
//
//  Created by Stephanie Reed on 11/5/26.
//

import SwiftUI

struct GroupsView: View {
    var refreshID: Int
    var isFullScreen = false
    /// Reports how many archived groups have their anniversary today (for the Archive badge).
    var onMemoriesTodayChanged: (Int) -> Void = { _ in }
    
    @EnvironmentObject private var session: AppSession
    @State private var viewModel = GroupsViewModel()
    @State private var revealViewModel = GroupRevealViewModel()
    @State private var revealRoute: RevealRoute?          // where we navigate to
    @State private var pendingRevealRoute: RevealRoute?   // held until the popup closes
    @State private var needsReloadOnReturn = false
    @State private var returnReloadID = 0
    
    var body: some View {
        SwiftUI.Group {
            if viewModel.isLoading {
                ProgressView("Loading groups...").foregroundStyle(.white)
            } else if let errorMessage = viewModel.errorMessage {
                ContentUnavailableView(
                    "Unable to Load Groups",
                    systemImage: "exclamationmark.triangle",
                    description: Text(errorMessage)
                ).foregroundStyle(.white)
            } else if viewModel.currentGroups.isEmpty {
                // Custom instead of ContentUnavailableView, which hides its icon in the
                // short 150pt home section.
                VStack(spacing: 6) {
                    Image(systemName: viewModel.groups.isEmpty ? "person.3" : "archivebox")
                        .font(.system(size: 40))
                    Text(viewModel.groups.isEmpty ? "No Groups Yet" : "No Current Groups")
                        .font(.title3.bold())
                    Text(viewModel.groups.isEmpty
                         ? "Groups you join will appear here."
                         : "Your past groups are in the Archive.")
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                // Archived groups live on the Archive page; most recently opened first.
                List(viewModel.currentGroups) { group in
                    NavigationLink {
                        GroupDetailsView(group: group)
                    } label: {
                        GroupRow(group: group)
                    }
                }
                .scrollContentBackground(.hidden)
            }
        }
        .frame(maxWidth: isFullScreen ? .infinity : nil)
        // On the home screen the list grows into whatever space the invites and buttons leave,
        // but never shrinks below 150pt so a couple of groups always show.
        .frame(minHeight: isFullScreen ? nil : 150, maxHeight: .infinity)
        .navigationDestination(item: $revealRoute) { route in
            revealDestination(for: route)
        }
        .onAppear {
            // Coming back from another screen: a group may have been edited, so reload first.
            if needsReloadOnReturn {
                needsReloadOnReturn = false
                returnReloadID += 1
            }
        }
        .onDisappear { needsReloadOnReturn = true }
        .task(id: "\(session.userID ?? "")-\(refreshID)-\(returnReloadID)") {
            await viewModel.loadGroups(for: session.userID)
            onMemoriesTodayChanged(viewModel.onThisDayGroups.count)
            revealViewModel.check(viewModel.groups)
        }
        //reveal: restarts when a group's reveal date changes, not just its id
        .task(id: viewModel.groups.map { "\($0.id ?? "")-\($0.revealAt.timeIntervalSince1970)" }) {
            await revealViewModel.watch(viewModel.groups)
        }
        .fullScreenCover(
            item: Binding(get: { revealViewModel.readyGroup }, set: { _ in }),
            onDismiss: {
                revealRoute = pendingRevealRoute
                pendingRevealRoute = nil
            }
        ) { group in
            PhotosReadyPopup(
                group: group,
                onGuess: { pendingRevealRoute = revealViewModel.guessTapped() },
                onRevealAlbum: { pendingRevealRoute = revealViewModel.revealAlbumTapped() },
                onClose: { revealViewModel.closeTapped() }
            )
            .presentationBackground(.clear)
        }
    }

    //reveal
    @ViewBuilder
    private func revealDestination(for route: RevealRoute) -> some View {
        switch route {
        case .guessPhotoTakers(let groupID):
            if let group = viewModel.groups.first(where: { $0.id == groupID }) {
                GuessPhotoTakersView(group: group) {
                    revealRoute = .album(groupID: groupID) // swap the game for the group page
                }
            }
        case .album(let groupID):
            if let group = viewModel.groups.first(where: { $0.id == groupID }) {
                GroupDetailsView(group: group)
            }
        }
    }
}
