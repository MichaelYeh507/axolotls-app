//
//  FriendsListViewModel.swift
//  Axolotls
//
//  Created by Stephanie Reed on 12/3/26.
//

import Foundation
import Observation

@MainActor
@Observable
final class FriendsListViewModel {
    var friends: [UserProfile] = []
    
    var isLoading = false
    var errorMessageLoading: String?
    
    var isSaving = false
    var errorMessageSaving: String?

    @ObservationIgnored
    private let store: FriendsStore

    init() {
        store = FirestoreFriendsStore()
    }

    init(store: FriendsStore) {
        self.store = store
    }
    
    func loadFriends(for userId: String?) async {
        guard let userId else {
            friends = []
            isLoading = false
            errorMessageLoading = "You must be signed in to view friends"
            return
        }
        
        isLoading = friends.isEmpty
        errorMessageLoading = nil
        
        do {
            let friendsData = try await store.friends(forUser: userId, status: "accepted")
            
            let friendUserIds = Array(Set(friendsData
                .map{
                    if $0.userId1 == userId {
                        $0.userId2
                    } else {
                        $0.userId1
                    }
                }))
            
            // A friend who has deleted their account has no profile left; leave them out.
            friends = try await friendUserIds.asyncCompactMap { userId in
                try await store.userProfile(id: userId)
            }
            
            isLoading = false
        } catch {
            friends = []
            isLoading = false
            errorMessageLoading = error.localizedDescription
        }
    }
    
    func removeFriend(curUserId: String?, friendId: String?) async -> Bool {
        guard let curUserId else {
            isSaving = false
            errorMessageSaving = "You must be signed in to remove a friend"
            return false
        }
        
        guard let friendId else {
            isSaving = false
            errorMessageSaving = "You must select a friend to remove them"
            return false
        }
        
        isSaving = true
        errorMessageSaving = nil
        
        do {
            let didDelete = try await store.deleteFriendship(between: curUserId, and: friendId)
            if !didDelete {
                isSaving = false
                errorMessageSaving = "This user is not marked as a friend"
                return false
            }
            
            isSaving = false
            return true
        } catch {
            isSaving = false
            errorMessageSaving = error.localizedDescription
            return false
        }
    }
}
