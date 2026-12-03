//
//  FriendsListViewModel.swift
//  Axolotls
//
//  Created by Stephanie Reed on 12/3/26.
//

import Observation
import FirebaseFirestore

@MainActor
@Observable
final class FriendsListViewModel {
    var friends: [UserProfile] = []
    
    var isLoading = false
    var errorMessageLoading: String?
    
    var isSaving = false
    var errorMessageSaving: String?
    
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
            let friendsSnapshot = try await Firestore.app
                .collection("friends")
                .whereFilter(Filter.orFilter([
                    Filter.whereField("user_id1", isEqualTo: userId),
                    Filter.whereField("user_id2", isEqualTo: userId)
                ]))
                .whereField("status", isEqualTo: "accepted")
                .getDocuments()
            
            let friendsData = try friendsSnapshot.documents.map {
                try $0.data(as: Friend.self)
            }
            
            let friendUserIds = Array(Set(friendsData
                .map{
                    if $0.userId1 == userId {
                        $0.userId2
                    } else {
                        $0.userId1
                    }
                }))
            
            friends = try await friendUserIds.asyncMap { userId in
                let snapshot = try await Firestore.app
                    .collection("users")
                    .document(userId)
                    .getDocument()

                guard snapshot.exists else {
                    throw FriendsListViewModelError.missingUser(userId)
                }

                return try snapshot.data(as: UserProfile.self)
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
            let friendSnapshot = try await Firestore.app
                .collection("friends")
                .whereFilter(Filter.orFilter([
                    Filter.whereField("user_id1", isEqualTo: curUserId),
                    Filter.whereField("user_id2", isEqualTo: curUserId)
                ]))
                .whereFilter(Filter.orFilter([
                    Filter.whereField("user_id1", isEqualTo: friendId),
                    Filter.whereField("user_id2", isEqualTo: friendId)
                ]))
                .getDocuments()
            
            if friendSnapshot.documents.count == 0 {
                isSaving = false
                errorMessageSaving = "This user is not marked as a friend"
                return false
            }
            
            let friendDocument = friendSnapshot.documents[0]
            try await friendDocument.reference.delete()
            
            isSaving = false
            return true
        } catch {
            isSaving = false
            errorMessageSaving = error.localizedDescription
            return false
        }
    }
    
    private enum FriendsListViewModelError: LocalizedError {
        case missingUser(String)
    
        var errorDescription: String? {
            switch self {
            case .missingUser(let userId):
                return "The user \(userId) could not be found."
            }
        }
    }
}
