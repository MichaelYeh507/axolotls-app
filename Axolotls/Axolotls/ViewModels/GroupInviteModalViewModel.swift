//
//  GroupInviteModalViewModel.swift
//  Axolotls
//
//  Created by Stephanie Reed on 11/7/26.
//

import Foundation
import Observation

@MainActor
@Observable
final class GroupInviteModalViewModel {
    var friends: [(UserProfile, Bool)] = []
    
    var isLoading = false
    var isSaving = false
    var errorMessage: String?
    var inviteErrorMessage: String?

    @ObservationIgnored
    private let store: GroupInviteStore

    init() {
        store = FirestoreGroupInviteStore()
    }

    init(store: GroupInviteStore) {
        self.store = store
    }

    func loadFriends(curUserId: String?, members: [UserProfile]) async {
        guard let curUserId else {
            friends = []
            isLoading = false
            errorMessage = "You must be signed in to view friends"
            return
        }

        let memberIds = members.compactMap(\.id)

        isLoading = true
        errorMessage = nil

        do {
            friends = try await store.fetchFriends(for: curUserId, excluding: memberIds)
                .map { ($0, false) }
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return
        }
    }
    
    func inviteFriends(groupId: String?) async -> Bool {
        guard let groupId else {
            isSaving = false
            inviteErrorMessage = "You must select a group to view it's details"
            return false
        }

        isSaving = true
        inviteErrorMessage = nil

        let selectedFriends = friends.filter{ $0.1 }.map{ $0.0 }

        do {
            for friend in selectedFriends {
                guard let friendId = friend.id else {
                    isSaving = false
                    inviteErrorMessage = "You must select a friend to invite them"
                    return false
                }

                let membership = Membership(
                    userId: friendId,
                    groupId: groupId,
                    role: "member",
                    membershipStatus: "pending",
                    joinedAt: nil,
                )

                try store.addMembership(membership)
            }
            isSaving = false
            return true
        } catch {
            isSaving = false
            inviteErrorMessage = error.localizedDescription
            return false
        }
    }
}
