//
//  FriendsListView.swift
//  Axolotls
//
//  Created by Stephanie Reed on 12/3/26.
//

import SwiftUI

struct FriendsListView: View {
    @EnvironmentObject private var session: AppSession
    @State private var viewModel = FriendsListViewModel()
    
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
            
            SwiftUI.Group {
                if viewModel.isLoading {
                    ProgressView("Loading friends...").foregroundStyle(.white)
                } else if let errorMessage = viewModel.errorMessageLoading {
                    ContentUnavailableView(
                        "Unable to Load Friends",
                        systemImage: "exclamationmark.triangle",
                        description: Text(errorMessage)
                    ).foregroundStyle(.white)
                } else if viewModel.friends.isEmpty {
                    ContentUnavailableView(
                        "No Friends Yet",
                        systemImage: "figure.2.arms.open",
                        description: Text("Friends will appear here.")
                    ).foregroundStyle(.white)
                } else {
                    List(viewModel.friends) { friend in
                        HStack{
                            VStack(alignment: .leading, spacing: 4) {
                                Text(friend.displayName)
                                    .font(.headline)
                                Text("@\(friend.username)")
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                            Spacer()

                            Button("Remove") {
                                Task {
                                    if await viewModel.removeFriend(
                                        curUserId: session.userID,
                                        friendId: friend.id
                                    ) {
                                        await viewModel.loadFriends(for: session.userID)
                                    }
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(coral)
                            .foregroundStyle(.black)
                            .disabled(viewModel.isSaving)
                        }
                    }
                    .scrollContentBackground(.hidden)
                }
            }
        }
        .task(id: session.userID) {
            await viewModel.loadFriends(for: session.userID)
        }
    }
}
