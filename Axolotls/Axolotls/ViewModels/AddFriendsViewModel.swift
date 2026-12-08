//
//  AddFriendsViewModel.swift
//  Axolotls
//
//  Created by Stephanie Reed on 12/2/26.
//

import Foundation
import Observation

@MainActor
@Observable
final class AddFriendsViewModel {
    var pendingFriends: [UserProfile] = []
    var knownUsers: [UserProfile] = []
    
    // Loading Friend Requests
    var isLoadingPending = false
    var errorMessagePending: String?
    
    // Loading Suggested Users
    var isLoadingKnown = false
    var errorMessageKnown: String?
    
    // Loading User Search
    var isLoadingUserSearch = false
    var errorMessageUserSearch: String?

    // Sending requests
    var isSaving = false
    var errorMessageRequest: String?
    var errorMessageUsernameRequest: String?
    
    // Accepting requests
    var isSavingAccept = false
    var errorMessageAccept: String?
    
    // Declining requests
    var isSavingDecline = false
    var errorMessageDecline: String?

    @ObservationIgnored
    private let store: FriendsStore

    init() {
        store = FirestoreFriendsStore()
    }

    init(store: FriendsStore) {
        self.store = store
    }
    
    func loadPending(for userId: String?) async {
        guard let userId else {
            pendingFriends = []
            isLoadingPending = false
            errorMessagePending = "You must be signed in to view friend requests"
            return
        }
        
        isLoadingPending = pendingFriends.isEmpty
        errorMessagePending = nil
        
        do {
            let friendData = try await store.pendingRequests(to: userId)
            
            let friendUserIds = friendData.map(\.userId1)
            
            pendingFriends = try await friendUserIds.asyncMap { userId in
                guard let user = try await store.userProfile(id: userId) else {
                    throw FriendsViewModelError.missingUserProfile(userId)
                }
                return user
            }
            
            isLoadingPending = false
            
        } catch {
            pendingFriends = []
            isLoadingPending = false
            errorMessagePending = error.localizedDescription
        }
    }

    func loadKnownUsers(for userId: String?) async {
        guard let userId else {
            knownUsers = []
            isLoadingKnown = false
            errorMessageKnown = "You must be signed in to view suggested users"
            return
        }

        isLoadingKnown = knownUsers.isEmpty // refreshes keep the list on screen instead of flashing a spinner
        errorMessageKnown = nil

        do {
            let membershipData = try await store.memberships(forUser: userId)

            let groupIds = Set(membershipData
                .filter { $0.membershipStatus == "active" }
                .map(\.groupId))

            let membershipsInGroups = try await groupIds.sorted().asyncMap { groupId in
                try await store.memberships(inGroup: groupId, excluding: userId)
            }

            let groupmateIds = Set(membershipsInGroups
                .flatMap { $0 }
                .filter { $0.membershipStatus == "active" }
                .map(\.userId))

            // Filter members to those that are not already friends
            let friendData = try await store.friends(forUser: userId, status: nil)
            let friendIds = Set(friendData.compactMap { friend -> String? in
                if friend.userId1 == userId {
                    return friend.userId2
                }
                if friend.userId2 == userId {
                    return friend.userId1
                }
                return nil
            })

            let knownUserIds = groupmateIds.subtracting(friendIds).sorted()
            knownUsers = try await knownUserIds.asyncMap { candidateId in
                guard let user = try await store.userProfile(id: candidateId) else {
                    throw FriendsViewModelError.missingUserProfile(candidateId)
                }
                return user
            }
            knownUsers.sort {
                $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
            }
            knownUsers = Array(knownUsers.prefix(5))
            isLoadingKnown = false

        } catch {
            knownUsers = []
            isLoadingKnown = false
            errorMessageKnown = error.localizedDescription
        }
    }
    
    func requestFriend(curUserId: String?, requestedUserId: String?) async -> Bool {
        guard let curUserId else {
            isSaving = false
            errorMessageRequest = "You must be signed in to request a friend"
            return false
        }
        
        guard let requestedUserId else {
            isSaving = false
            errorMessageRequest = "You must select a user to request them"
            return false
        }
        
        isSaving = true
        errorMessageRequest = nil
        
        do {
            let existingFriends = try await store.friends(forUser: curUserId, status: nil)
            let isAlreadyFriends = existingFriends.contains { friend in
                (friend.userId1 == curUserId && friend.userId2 == requestedUserId)
                    || (friend.userId1 == requestedUserId && friend.userId2 == curUserId)
            }

            guard !isAlreadyFriends else {
                isSaving = false
                errorMessageRequest = "You are already friends with this user"
                return false
            }

            let friend = Friend(
                userId1: curUserId,
                userId2: requestedUserId,
                status: "pending"
            )
            
            try store.addFriend(friend)
            
            isSaving = false
            return true
        } catch {
            isSaving = false
            errorMessageRequest = error.localizedDescription
            return false
        }
    }
    
    func acceptRequest(curUserId: String?, requestUserId: String?) async -> Bool {
        guard let curUserId else {
            isSavingAccept = false
            errorMessageAccept = "You must be signed in to accept a request"
            return false
        }
        
        guard let requestUserId else {
            isSavingAccept = false
            errorMessageAccept = "You must select a user to accept their request"
            return false
        }
        
        isSavingAccept = true
        errorMessageAccept = nil
        
        do {
            let didUpdate = try await store.updateFriendRequest(
                from: requestUserId,
                to: curUserId,
                status: "accepted"
            )
            if !didUpdate {
                isSavingAccept = false
                errorMessageAccept = "No request from this friend was found"
                return false
            }
            
            isSavingAccept = false
            
            return true
        } catch {
            isSavingAccept = false
            errorMessageAccept = error.localizedDescription
            return false
        }
    }
    
    func declineRequest(curUserId: String?, requestUserId: String?) async -> Bool {
        guard let curUserId else {
            isSavingDecline = false
            errorMessageDecline = "You must be signed in to decline a request"
            return false
        }
        
        guard let requestUserId else {
            isSavingDecline = false
            errorMessageDecline = "You must select a user to decline their request"
            return false
        }
        
        isSavingDecline = true
        errorMessageDecline = nil
        
        do {
            let didDelete = try await store.deleteFriendRequest(from: requestUserId, to: curUserId)
            if !didDelete {
                isSavingDecline = false
                errorMessageDecline = "No request from this friend was found"
                return false
            }
            
            isSavingDecline = false
            return true
        } catch {
            isSavingDecline = false
            errorMessageDecline = error.localizedDescription
            return false
        }
    }

    func requestByUser(curUserId: String?, username: String?) async -> Bool {
        errorMessageUsernameRequest = nil

        guard let curUserId else {
            errorMessageUsernameRequest = "You must be signed in to request a friend"
            return false
        }

        guard let user = await findUser(for: username) else {
            errorMessageUsernameRequest = errorMessageUserSearch
            return false
        }

        guard let requestedUserId = user.id else {
            errorMessageUsernameRequest = "The requested user's profile could not be found"
            return false
        }

        guard requestedUserId != curUserId else {
            errorMessageUsernameRequest = "You can't send a friend request to yourself"
            return false
        }

        let succeeded = await requestFriend(
            curUserId: curUserId,
            requestedUserId: requestedUserId
        )
        if !succeeded {
            errorMessageUsernameRequest = errorMessageRequest
        }
        return succeeded
    }

    func findUser(for username: String?) async -> UserProfile? {
        guard let username else {
            isLoadingUserSearch = false
            errorMessageUserSearch = "You must select a username to find a user"
            return nil
        }

        let normalizedUsername = AccountService.normalize(username)
        guard AccountService.isValid(username: normalizedUsername) else {
            isLoadingUserSearch = false
            errorMessageUserSearch = "Enter a valid username"
            return nil
        }

        isLoadingUserSearch = true
        errorMessageUserSearch = nil

        do {
            guard let claim = try await store.usernameClaim(username: normalizedUsername) else {
                isLoadingUserSearch = false
                errorMessageUserSearch = "No user found with username @\(normalizedUsername)"
                return nil
            }

            guard let user = try await store.userProfile(id: claim.userId) else {
                throw FriendsViewModelError.missingUserProfile(claim.userId)
            }

            isLoadingUserSearch = false
            return user
        } catch {
            isLoadingUserSearch = false
            errorMessageUserSearch = error.localizedDescription
            return nil
        }
    }

    private enum FriendsViewModelError: LocalizedError {
        case missingUserProfile(String)

        var errorDescription: String? {
            switch self {
            case .missingUserProfile(let userId):
                return "The user profile \(userId) could not be found."
            }
        }
    }
}
