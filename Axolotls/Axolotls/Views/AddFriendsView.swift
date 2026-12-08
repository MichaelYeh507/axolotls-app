//
//  AddFriendsView.swift
//  Axolotls
//
//  Created by Stephanie Reed on 12/2/26.
//

import SwiftUI

struct AddFriendsView: View {
    @EnvironmentObject private var session: AppSession
    @State private var viewModel = AddFriendsViewModel()
    @State private var username = ""
    @State private var usernameRequestSent = false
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
                VStack(alignment: .leading, spacing: 8) {
                    Text("Add by Username")
                        .font(.headline.bold())

                    HStack(spacing: 8) {
                        HStack(spacing: 4) {
                            Text("@")
                            TextField("username", text: $username)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .textContentType(.username)
                                .submitLabel(.send)
                                .onSubmit(sendUsernameRequest)
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 44)
                        .background(.white.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))

                        Button(action: sendUsernameRequest) {
                            if viewModel.isLoadingUserSearch || viewModel.isSaving {
                                ProgressView()
                                    .tint(.black)
                            } else {
                                Text("Request")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(coral)
                        .foregroundStyle(.black)
                        .disabled(
                            username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                || viewModel.isLoadingUserSearch
                                || viewModel.isSaving
                        )
                    }

                    if let errorMessage = viewModel.errorMessageUsernameRequest {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                    } else if usernameRequestSent && username.isEmpty {
                        Text("Friend request sent.")
                            .foregroundStyle(.white)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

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

    private func sendUsernameRequest() {
        Task {
            let succeeded = await viewModel.requestByUser(
                curUserId: session.userID,
                username: username
            )
            usernameRequestSent = succeeded
            if succeeded {
                username = ""
            }
        }
    }
    
}
