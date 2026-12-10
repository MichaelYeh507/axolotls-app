//
//  InvitesViewModel.swift
//  Axolotls
//
//  Created by Stephanie Reed on 11/7/26.
//

import Foundation
import Observation
import FirebaseFirestore

@MainActor
@Observable
final class InvitesViewModel {
    var isSaving = false
    var isLoading = false
    var errorMessage: String?
    var inviter: UserProfile?

    private let store: FriendsStore

    init(store: FriendsStore = FirestoreFriendsStore()) {
        self.store = store
    }
    
    func acceptInvite(userId: String?, groupId: String?) async -> Bool {
        guard let userId else {
            isSaving = false
            errorMessage = "You must be signed in to accept an invite"
            return false
        }
        guard let groupId else {
            isSaving = false
            errorMessage = "You must select a group to accept it's invite"
            return false
        }
        
        isSaving = true
        errorMessage = nil
        
        do {
            let didUpdate = try await store.updateMembership(
                userId: userId,
                groupId: groupId,
                status: "active"
            )
            if !didUpdate {
                isSaving = false
                errorMessage = "No invite for this group was found"
                return false
            }
            
            isSaving = false
            return true
        } catch {
            isSaving = false
            errorMessage = error.localizedDescription
            return false
        }
    }
    
    func findInviter(groupId: String?, curUserId: String?) async {
        guard let groupId else {
            isLoading = false
            inviter = nil
            errorMessage = "You must select a group to view invite details"
            return
        }
        guard let curUserId else {
            isLoading = false
            inviter = nil
            errorMessage = "You must signed in to view invite details"
            return
        }

        isLoading = true
        inviter = nil
        errorMessage = nil

        do {
            inviter = try await store.fetchInviter(groupId: groupId, curUserId: curUserId)
            isLoading = false
            if inviter == nil {
                errorMessage = "The inviter's profile could not be found"
            }
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }

    func declineInvite(userId: String?, groupId: String?) async -> Bool {
        guard let userId else {
            isSaving = false
            errorMessage = "You must be signed in to decline an invite"
            return false
        }
        guard let groupId else {
            isSaving = false
            errorMessage = "You must select a group to decline it's invite"
            return false
        }
        
        isSaving = true
        errorMessage = nil
        
        do {
            let didDelete = try await store.deleteMembership(userId: userId, groupId: groupId)
            if !didDelete {
                isSaving = false
                errorMessage = "No invite for this group was found"
                return false
            }
            
            isSaving = false
            return true
        } catch {
            isSaving = false
            errorMessage = error.localizedDescription
            return false
        }
    }
}
