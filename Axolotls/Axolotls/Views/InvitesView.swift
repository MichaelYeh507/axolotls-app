//
//  InvitesView.swift
//  Axolotls
//
//  Created by Stephanie Reed on 11/7/26.
//

import SwiftUI

struct InvitesView: View {
    var pendingGroups: [Group]
    var refreshPending: () async -> Void
    var isFullScreen = false
    
    @EnvironmentObject private var session: AppSession
    @State private var viewModel = InvitesViewModel()

    var body: some View {
        let coral = Color(red: 0.9921, green: 0.5882, blue: 0.5098)

        VStack(spacing: 0) {
            if !isFullScreen && !pendingGroups.isEmpty {
                HStack {
                    Text("Invites")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Spacer()
                    NavigationLink("See All") {
                        InvitesView(
                            pendingGroups: pendingGroups,
                            refreshPending: refreshPending,
                            isFullScreen: true
                        )
                        .background {
                            LinearGradient(
                                colors: [PhotosTheme.darkPurple, PhotosTheme.mediumPurple],
                                startPoint: .trailing,
                                endPoint: .bottomLeading
                            )
                            .ignoresSafeArea()
                        }
                        .navigationTitle("Invites")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbarColorScheme(.dark, for: .navigationBar)
                    }
                    .foregroundStyle(coral)
                }
                .padding(.horizontal)
            }

            SwiftUI.Group {
                if !pendingGroups.isEmpty {
                    List(pendingGroups) { group in
                        HStack {
                            Text("You were invited to join \(group.name)")
                            Button {
                                Task {
                                    let accepted = await viewModel.acceptInvite(
                                        userId: session.userID,
                                        groupId: group.id
                                    )
                                    if accepted {
                                        await refreshPending()
                                    }
                                }
                            } label: {
                                Image(systemName: "checkmark")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .accessibilityLabel("Accept invite")
                            .buttonStyle(.bordered)
                            .buttonBorderShape(.circle)
                            .tint(.green)

                            Button {
                                Task {
                                    let accepted = await viewModel.declineInvite(
                                        userId: session.userID,
                                        groupId: group.id
                                    )
                                    if accepted {
                                        await refreshPending()
                                    }
                                }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .accessibilityLabel("Decline invite")
                            .buttonStyle(.bordered)
                            .buttonBorderShape(.circle)
                            .tint(.red)
                        }
                        .padding(.vertical, 2)
                        .listRowInsets(
                            EdgeInsets(top: 2, leading: 20, bottom: 2, trailing: 8)
                        )
                    }
                    .scrollContentBackground(.hidden)
                } else if isFullScreen {
                    ContentUnavailableView(
                        "No Pending Invites",
                        systemImage: "envelope",
                        description: Text("Invitations you receive will appear here.")
                    )
                }
            }
        }
        .frame(height: isFullScreen ? nil : 125)
        .frame(maxHeight: isFullScreen ? .infinity : nil)
    }
}
