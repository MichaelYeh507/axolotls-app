//
//  JoinGroupViewModel.swift
//  Axolotls
//
//  Created by Stephanie Reed on 11/7/26.
//

import Foundation

@MainActor
final class JoinGroupViewModel {
    var isSaving = false
    var errorMessage: String?

    private let findGroupID: (String) async throws -> String?
    private let membershipExists: (String, String) async throws -> Bool
    private let addMembership: (Membership) throws -> Void

    init() {
        let store = FirestoreJoinGroupStore()
        findGroupID = { joinCode in
            try await store.findGroupID(joinCode: joinCode)
        }
        membershipExists = { userId, groupId in
            try await store.membershipExists(userId: userId, groupId: groupId)
        }
        addMembership = { membership in
            try store.addMembership(membership)
        }
    }

    init(store: JoinGroupStore) {
        findGroupID = { joinCode in
            try await store.findGroupID(joinCode: joinCode)
        }
        membershipExists = { userId, groupId in
            try await store.membershipExists(userId: userId, groupId: groupId)
        }
        addMembership = { membership in
            try store.addMembership(membership)
        }
    }

    init(
        findGroupID: @escaping (String) async throws -> String?,
        membershipExists: @escaping (String, String) async throws -> Bool,
        addMembership: @escaping (Membership) throws -> Void
    ) {
        self.findGroupID = findGroupID
        self.membershipExists = membershipExists
        self.addMembership = addMembership
    }
    
    func joinGroup(joinCode: String?, userId: String?) async -> Bool {
        guard let userId else {
            errorMessage = "You must be signed in to join a group."
            return false
        }
        guard let joinCode else {
            errorMessage = "Enter the 6-digit code to join a group."
            return false
        }
        
        isSaving = true
        errorMessage = nil
        
        do {
            guard let groupId = try await findGroupID(joinCode) else {
                isSaving = false
                errorMessage = "No group with this code was found."
                return false
            }
            
            if try await membershipExists(userId, groupId) {
                isSaving = false
                errorMessage = "Already in this group"
                return false
            }
            
            let membership = Membership(
                userId: userId,
                groupId: groupId,
                role: "member",
                membershipStatus: "active",
                joinedAt: Date()
            )
            
            try addMembership(membership)
                
            isSaving = false
            return true
        } catch {
            isSaving = false
            errorMessage = error.localizedDescription
            return false
        }
    }

}
