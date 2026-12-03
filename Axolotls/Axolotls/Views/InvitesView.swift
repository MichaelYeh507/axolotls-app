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
    
    @State private var selectedGroup: Group?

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
                        Button {
                            selectedGroup = group
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("You were invited to \(group.name)")
                                        .font(.headline)
                                }
                                Spacer()
                                Image(systemName: "info.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        .listRowInsets(
                            EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 12)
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
        .fullScreenCover(item: $selectedGroup) { group in
            InviteDetailsPopup(group: group) {
                await refreshPending()
            }
            .presentationBackground(.clear)
        }
    }
}
