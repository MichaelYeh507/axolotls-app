//
//  GroupInviteModalView.swift
//  Axolotls
//
//  Created by Stephanie Reed on 11/7/26.
//

import SwiftUI

struct GroupInviteModalView: View {
    var group: Group
    var members: [UserProfile]
    
    @EnvironmentObject private var session: AppSession
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel = GroupInviteModalViewModel()
    
    var body: some View {
        ZStack {
            ScreenBackground()
            
            VStack {
                Text("Invite Friends").font(.largeTitle).bold()
                VStack {
                    HStack {
                        Text("Group invite code").bold()
                    }
                    .frame(
                        maxWidth: .infinity,
                        alignment: .leading
                    )
                    .padding()
                    SegmentedJoinCodeView(joinCode: group.joinCode)
                    Button("Copy") {
                        UIPasteboard.general.string = group.joinCode
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.roundedRectangle)
                    .foregroundStyle(.black)
                    .tint(AppTheme.coral)
                
                    HStack {
                        Text("Invite from friends list").bold()
                    }
                    .frame(
                        maxWidth: .infinity,
                        alignment: .leading
                    )
                    .padding()
                    SwiftUI.Group {
                        if viewModel.isLoading {
                            ProgressView("Loading friends...")
                        } else if viewModel.errorMessage != nil {
                            Text("Unable to load friends.")
                        } else if viewModel.friends.isEmpty {
                            Text("Your friends will appear here.")
                        } else {
                            List(viewModel.friends.indices, id: \.self) { index in
                                HStack {
                                    Text(viewModel.friends[index].0.username)
                                    Spacer()
                                    Button {
                                        viewModel.friends[index].1.toggle()
                                    } label: {
                                        Image(systemName: viewModel.friends[index].1
                                            ? "checkmark.circle.fill"
                                            : "circle")
                                    }
                                    .accessibilityLabel(
                                        viewModel.friends[index].1
                                            ? "Remove \(viewModel.friends[index].0.username)"
                                            : "Add \(viewModel.friends[index].0.username)"
                                    )
                                }.foregroundStyle(colorScheme == .dark ? .white : .black)
                            }
                        }
                    }
                    HStack {
                        Button("Cancel") {
                            dismiss()
                        }
                        .buttonStyle(.borderedProminent)
                        .buttonBorderShape(.roundedRectangle)
                        .controlSize(.large)
                        .foregroundStyle(.black)
                        .tint(AppTheme.coral)
                        
                        Button("Send") {
                            Task {
                                if await viewModel.inviteFriends(
                                    groupId: group.id,
                                    curUserId: session.userID
                                ) {
                                    dismiss()
                                }
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .buttonBorderShape(.roundedRectangle)
                        .controlSize(.large)
                        .foregroundStyle(.black)
                        .tint(AppTheme.coral)
                    }
                }
            }
            .task(id: session.userID) {
                await viewModel.loadFriends(curUserId: session.userID, members: members)
            }
            .foregroundStyle(.white)
            .frame(alignment: .leading)
            .padding()
        }
    }
}
