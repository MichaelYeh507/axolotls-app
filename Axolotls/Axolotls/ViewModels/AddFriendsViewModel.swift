//
//  FriendsViewModel.swift
//  Axolotls
//
//  Created by Stephanie Reed on 12/2/26.
//

import Observation
import FirebaseFirestore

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
            let friendSnapshot = try await Firestore.app
                .collection("friends")
                .whereField("user_id2", isEqualTo: userId)
                .whereField("status", isEqualTo: "pending")
                .getDocuments()
            
            let friendData = try friendSnapshot.documents.map{
                try $0.data(as: Friend.self)
            }
            
            let friendUserIds = friendData.map(\.userId1)
            
            pendingFriends = try await friendUserIds.asyncMap { userId in
                let snapshot = try await Firestore.app
                    .collection("users")
                    .document(userId)
                    .getDocument()

                guard snapshot.exists else {
                    throw FriendsViewModelError.missingUserProfile(userId)
                }

                return try snapshot.data(as: UserProfile.self)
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
            // Find memberships with this user
            let membershipSnapshot = try await Firestore.app
                .collection("membership")
                .whereField("user_id", isEqualTo: userId)
                .getDocuments()

            // Convert to Membership objects
            let membershipData = try membershipSnapshot.documents.map {
                try $0.data(as: Membership.self)
            }

            // Extract group ids associated with this user
            let groupIds = Set(membershipData
                .filter { $0.membershipStatus == "active" }
                .map(\.groupId))

            // All members of the same groups (excluding this user, no duplicates)
            let membershipsInGroups = try await groupIds.sorted().asyncMap { groupId in
                let snapshot = try await Firestore.app
                    .collection("membership")
                    .whereField("group_id", isEqualTo: groupId)
                    .whereField("user_id", isNotEqualTo: userId)
                    .getDocuments()

                return try snapshot.documents.map {
                    try $0.data(as: Membership.self)
                }
            }

            let groupmateIds = Set(membershipsInGroups
                .flatMap { $0 }
                .filter { $0.membershipStatus == "active" }
                .map(\.userId))

            // Filter members to those that are not already friends
            let friendSnapshot = try await Firestore.app
                .collection("friends")
                .whereFilter(Filter.orFilter([
                    Filter.whereField("user_id1", isEqualTo: userId),
                    Filter.whereField("user_id2", isEqualTo: userId)
                ]))
                .getDocuments()

            let friendData = try friendSnapshot.documents.map {
                try $0.data(as: Friend.self)
            }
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
                let snapshot = try await Firestore.app
                    .collection("users")
                    .document(candidateId)
                    .getDocument()

                guard snapshot.exists else {
                    throw FriendsViewModelError.missingUserProfile(candidateId)
                }

                return try snapshot.data(as: UserProfile.self)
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
            let friendSnapshot = try await Firestore.app
                .collection("friends")
                .whereFilter(Filter.orFilter([
                    Filter.whereField("user_id1", isEqualTo: curUserId),
                    Filter.whereField("user_id2", isEqualTo: curUserId)
                ]))
                .getDocuments()

            let existingFriends = try friendSnapshot.documents.map {
                try $0.data(as: Friend.self)
            }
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
            
            try Firestore.app
                .collection("friends")
                .addDocument(from: friend)
            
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
            let friendSnapshot = try await Firestore.app
                .collection("friends")
                .whereField("user_id1", isEqualTo: requestUserId)
                .whereField("user_id2", isEqualTo: curUserId)
                .getDocuments()
            
            if friendSnapshot.documents.count == 0 {
                isSavingAccept = false
                errorMessageAccept = "No request from this friend was found"
                return false
            }
            
            let friendDocument = friendSnapshot.documents[0]
            
            try await friendDocument.reference.updateData([
                "status": "accepted"
            ])
            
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
            let friendSnapshot = try await Firestore.app
                .collection("friends")
                .whereField("user_id1", isEqualTo: requestUserId)
                .whereField("user_id2", isEqualTo: curUserId)
                .getDocuments()
            
            if friendSnapshot.documents.count == 0 {
                isSavingDecline = false
                errorMessageDecline = "No request from this friend was found"
                return false
            }
            
            let friendDocument = friendSnapshot.documents[0]
            try await friendDocument.reference.delete()
            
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
            let usernameSnapshot = try await Firestore.app
                .collection("usernames")
                .document(normalizedUsername)
                .getDocument()

            guard usernameSnapshot.exists else {
                isLoadingUserSearch = false
                errorMessageUserSearch = "No user found with username @\(normalizedUsername)"
                return nil
            }

            let claim = try usernameSnapshot.data(as: UsernameClaim.self)
            let userSnapshot = try await Firestore.app
                .collection("users")
                .document(claim.userId)
                .getDocument()

            guard userSnapshot.exists else {
                throw FriendsViewModelError.missingUserProfile(claim.userId)
            }

            let userData = try userSnapshot.data(as: UserProfile.self)
            isLoadingUserSearch = false
            return userData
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
