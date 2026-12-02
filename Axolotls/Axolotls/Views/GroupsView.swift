//
//  GroupsView.swift
//  Axolotls
//
//  Created by Stephanie Reed on 11/5/26.
//

import SwiftUI

struct GroupsView: View {
    var refreshID: Int
    
    @EnvironmentObject private var session: AppSession
    @State private var viewModel = GroupsViewModel()
    @State private var revealViewModel = GroupRevealViewModel()
    @State private var revealRoute: RevealRoute?          // where we navigate to
    @State private var pendingRevealRoute: RevealRoute?   // held until the popup closes
    @State private var needsReloadOnReturn = false
    @State private var returnReloadID = 0
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Your Groups")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                NavigationLink("See All") {
                    GroupListScreen(kind: .current)
                }
                .font(.subheadline.weight(.semibold))
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .controlSize(.small)
                .tint(.white)
            }
            .padding(.horizontal, 20)

            SwiftUI.Group {
                if viewModel.isLoading {
                    ProgressView("Loading groups...")
                        .frame(maxWidth: .infinity, minHeight: 120)
                } else if let errorMessage = viewModel.errorMessage {
                    ContentUnavailableView(
                        "Unable to Load Groups",
                        systemImage: "exclamationmark.triangle",
                        description: Text(errorMessage)
                    )
                } else if viewModel.currentGroups.isEmpty {
                    ContentUnavailableView(
                        "No Groups Yet",
                        systemImage: "person.3",
                        description: Text("Groups you join will appear here.")
                    )
                } else {
                    // Most recently opened first; scrolls within a capped height so the
                    // archive button below always has room.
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
            .frame(maxHeight: 300)
        }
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
                onRevealAlbum: { pendingRevealRoute = revealViewModel.revealAlbumTapped() }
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
