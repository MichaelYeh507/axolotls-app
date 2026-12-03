//
//  FriendsView.swift
//  Axolotls
//
//  Created by Stephanie Reed on 12/2/26.
//

import SwiftUI

struct AddFriendsView: View {
    @EnvironmentObject private var session: AppSession
    @State private var viewModel = AddFriendsViewModel()
    @Environment(\.colorScheme) private var colorScheme
    
    var body: some View {
        let darkPurple = Color(red: 0.2196, green: 0.1568, blue: 0.3058)
        let mediumPurple = Color(red: 0.4117, green: 0.2941, blue: 0.5764)
        let coral = Color(red: 0.9921, green: 0.5882, blue: 0.5098)
        
        ZStack {
            LinearGradient(
                gradient: Gradient(colors: [darkPurple, mediumPurple]),
                startPoint: .trailing,
                endPoint: .bottomLeading
            )
            .ignoresSafeArea()
            
            VStack {
                SwiftUI.Group {
                    if viewModel.isLoadingPending {
                        ProgressView("Loading requests...").foregroundStyle(.white)
                    } else if !viewModel.pendingFriends.isEmpty {
                        Text("Friend Requests")
                            .font(.headline.bold())
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.leading, 20)
                        if let errorMessage = viewModel.errorMessageAccept ?? viewModel.errorMessageDecline {
                            Text(errorMessage)
                                .foregroundStyle(.red)
                        }
                        List(viewModel.pendingFriends) { user in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(user.displayName)
                                            .font(.headline)
                                        Text("@\(user.username)")
                                            .foregroundStyle(.secondary)
                                            .lineLimit(2)
                                    }
                                    Spacer()

                                    Button("Accept") {
                                        Task {
                                            if await viewModel.acceptRequest(
                                                curUserId: session.userID,
                                                requestUserId: user.id
                                            ) {
                                                await viewModel.loadPending(for: session.userID)
                                            }
                                        }
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(coral)
                                    .foregroundStyle(.black)
                                    .disabled(viewModel.isSavingAccept || viewModel.isSavingDecline)

                                    Button("Decline", role: .destructive) {
                                        Task {
                                            if await viewModel.declineRequest(
                                                curUserId: session.userID,
                                                requestUserId: user.id
                                            ) {
                                                await viewModel.loadPending(for: session.userID)
                                            }
                                        }
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(.white)
                                    .disabled(viewModel.isSavingAccept || viewModel.isSavingDecline)
                                }
                            }
                            .foregroundStyle(colorScheme == .dark ? .white : .black)
                        }
                        .scrollContentBackground(.hidden)
                    }
                }
                SwiftUI.Group {
                    if viewModel.isLoadingKnown {
                        ProgressView("Loading suggested users...").foregroundStyle(.white)
                    } else if !viewModel.knownUsers.isEmpty {
                        Text("People You Might Know")
                            .font(.headline.bold())
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.leading, 20)
                        List(viewModel.knownUsers) { user in
                            HStack{
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(user.displayName)
                                        .font(.headline)
                                    Text("@\(user.username)")
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                                Spacer()

                                Button("Request") {
                                    Task {
                                        if await viewModel.requestFriend(
                                            curUserId: session.userID,
                                            requestedUserId: user.id
                                        ) {
                                            await viewModel.loadKnownUsers(for: session.userID)
                                        }
                                    }
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(coral)
                                .foregroundStyle(.black)
                                .disabled(viewModel.isSaving)
                            }.foregroundStyle(colorScheme == .dark ? .white : .black)
                        }
                        .scrollContentBackground(.hidden)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .task(id: session.userID) {
                await viewModel.loadPending(for: session.userID)
                await viewModel.loadKnownUsers(for: session.userID)
            }
        }
        .foregroundStyle(.white)
    }
    
}
