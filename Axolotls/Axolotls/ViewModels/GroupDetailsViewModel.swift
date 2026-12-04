//
//  GroupDetailsViewModel.swift
//  Axolotls
//
//  Created by Stephanie Reed on 11/7/26.
//

import Foundation
import Observation

@MainActor
@Observable
final class GroupDetailsViewModel {
    var members: [UserProfile] = []
    
    var isLoading = false
    var errorMessage: String?
    
    var isSaving = false
    var leaveErrorMessage: String?
    var lastOpenedErrorMessage: String?

    @ObservationIgnored
    private let store: GroupDetailsStore

    init() {
        store = FirestoreGroupDetailsStore()
    }

    init(store: GroupDetailsStore) {
        self.store = store
    }
    
    func loadMembers(groupId: String?, curUserId: String?) async {
        guard let curUserId else {
            members = []
            isLoading = false
            errorMessage = "You must be signed in to view group details"
            return
        }
        guard let groupId else {
            members = []
            isLoading = false
            errorMessage = "You must select a group to view it's details"
            return
        }
        
        isLoading = true
        errorMessage = nil
        
        do {
            members = try await store.fetchMembers(groupId: groupId, excluding: curUserId)
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return
        }
    }

    func markOpened(groupId: String?, userId: String?) async {
        lastOpenedErrorMessage = nil

        guard let userId else {
            lastOpenedErrorMessage = "You must be signed in to update group activity"
            return
        }
        guard let groupId else {
            lastOpenedErrorMessage = "You must select a group to update its activity"
            return
        }

        do {
            try await store.markOpened(groupId: groupId, userId: userId)
        } catch {
            lastOpenedErrorMessage = error.localizedDescription
        }
    }
    
    func leaveGroup(groupId: String?, userId: String?) async -> Bool {
        guard let userId else {
            isSaving = false
            leaveErrorMessage = "You must be signed in to leave a group"
            return false
        }
        guard let groupId else {
            isSaving = false
            leaveErrorMessage = "You must select a group to leave it"
            return false
        }
        
        isSaving = true
        leaveErrorMessage = nil
        
        do {
            let didLeave = try await store.leaveGroup(groupId: groupId, userId: userId)
            if !didLeave {
                isSaving = false
                leaveErrorMessage = "The group was not found"
                return false
            }
            
            isSaving = false
            return true
        } catch {
            isSaving = false
            leaveErrorMessage = error.localizedDescription
            return false
        }
    }
}
