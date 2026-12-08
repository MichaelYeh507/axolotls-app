//
//  GroupDetailsView.swift
//  Axolotls
//
//  Created by Stephanie Reed on 11/5/26.
//

import SwiftUI

struct GroupDetailsView: View {
    @State private var group: Group
    
    @EnvironmentObject private var session: AppSession
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @State private var invitePopup = false
    @State private var viewModel = GroupDetailsViewModel()
    @State private var showConfirmation = false
    @State private var photosRefreshID = 0
    @State private var showGame = false
    @State private var canPlayGame = false // the game shows real photos, so it waits for the reveal

    init(group: Group) {
        _group = State(initialValue: group)
    }
    
    var body: some View {
        let darkPurple = Color(red: 0.2196, green: 0.1568, blue: 0.3058)
        let mediumPurple = Color(red: 0.4117, green: 0.2941, blue: 0.5764)
        let coral = Color(red: 0.9921, green: 0.5882, blue: 0.5098)
        
        ZStack {
            LinearGradient(
              gradient: Gradient(colors: [darkPurple, mediumPurple]),
              startPoint: .trailing,
              endPoint: .bottomLeading
            ).ignoresSafeArea()

            NavigationStack {
                VStack(alignment: .leading, spacing: 16) {
                    Text(group.name)
                        .font(.largeTitle).bold()
                    Text(group.description)
                        .multilineTextAlignment(.leading)

                    if let errorMessage = viewModel.lastOpenedErrorMessage {
                        Text("Could not update the recent group order: \(errorMessage)")
                            .font(.footnote)
                            .foregroundStyle(.white.opacity(0.8))
                    }

                    HStack {
                        Button("Invite People") {
                            invitePopup.toggle()
                        }.sheet(isPresented: $invitePopup) {
                            GroupInviteModalView(group: group, members: viewModel.members)
                        }
                        .buttonStyle(.borderedProminent)
                        .buttonBorderShape(.roundedRectangle)
                        .controlSize(.large)
                        .foregroundStyle(.black)
                        .tint(coral)
                        
                        if (canPlayGame) {
                            Button("Play Game") {
                                showGame = true
                            }
                            .buttonStyle(.borderedProminent)
                            .buttonBorderShape(.roundedRectangle)
                            .controlSize(.large)
                            .foregroundStyle(.black)
                            .tint(coral)
                        }
                    }
                    .frame(maxWidth: .infinity)

                    GroupCameraButton(group: group) { // Part C: photos taken here go to this group
                        photosRefreshID += 1
                    }

                    Text("Members")
                        .font(.title).bold()
                    SwiftUI.Group {
                        if viewModel.isLoading {
                            ProgressView("Loading members...")
                        } else if viewModel.errorMessage != nil {
                            Text("Unable to load members")
                        } else if viewModel.members.isEmpty {
                            Text("Members added to the group will appear here.")
                        } else {
                            ScrollView(.horizontal, showsIndicators: false) {
                                LazyHStack(spacing: 12) {
                                    ForEach(viewModel.members) { member in
                                        Text(member.username)
                                            .foregroundStyle(.black)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background(.white.opacity(0.9))
                                            .clipShape(Capsule())
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                            .frame(height: 50)
                        }
                    }

                    Text("Photos")
                        .font(.title).bold()
                    GroupGalleryView(group: group, refreshID: photosRefreshID)
                        .id(group.revealAt) // rebuilt when Edit Group moves the end, so the lock follows the new time
                }
                .frame(
                    maxWidth: .infinity,
                    maxHeight: .infinity,
                    alignment: .topLeading
                )
                .padding()
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        NavigationLink("Edit Group") {
                            EditGroupView(group: group) { updatedGroup in
                                group = updatedGroup
                            }
                        }
                        Button("Leave Group", role: .destructive) {
                            showConfirmation = true
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                    }
                    .foregroundStyle(colorScheme == .dark ? .white : .black)
                    .confirmationDialog(
                        "Permanently leave the group?",
                        isPresented: $showConfirmation,
                        titleVisibility: .visible
                    ) {
                        Button("Leave Group", role: .destructive) {
                            Task {
                                if await viewModel.leaveGroup(
                                    groupId: group.id,
                                    userId: session.userID
                                ) {
                                    dismiss()
                                }
                            }
                        }
                        Button("Cancel", role: .cancel) { }
                    } message: {
                        Text("You cannot undo this action.")
                    }
                }
            }
            .navigationDestination(isPresented: $showGame) {
                GuessPhotoTakersView(group: group) {
                    showGame = false
                }
            }
            .foregroundStyle(.white)
            .task(id: session.userID) {
                await viewModel.loadMembers(groupId: group.id, curUserId: session.userID)
            }
            .task(id: "\(session.userID ?? "")-\(group.id ?? "")") {
                await viewModel.markOpened(groupId: group.id, userId: session.userID)
            }
            .task(id: group.revealAt) {
                let wait = group.revealAt.timeIntervalSinceNow
                canPlayGame = wait <= 0 // hidden again if Edit Group moved the end later
                if wait > 0 {
                    do {
                        try await Task.sleep(for: .seconds(wait + 0.1))
                    } catch {
                        return // view went away
                    }
                }
                canPlayGame = true
            }
        }
    }
}
