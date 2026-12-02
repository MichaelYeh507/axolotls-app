//
//  GroupDetailsViewModel.swift
//  Axolotls
//
//  Created by Stephanie Reed on 11/7/26.
//

import Observation
import FirebaseFirestore

@MainActor
@Observable
final class GroupDetailsViewModel {
    var members: [UserProfile] = []
    
    var isLoading = false
    var errorMessage: String?
    
    var isSaving = false
    var leaveErrorMessage: String?
    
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
            let membershipSnapshot = try await Firestore.app
                .collection("membership")
                .whereField("group_id", isEqualTo: groupId)
                .getDocuments()
            
            let memberships = try membershipSnapshot.documents.map {
                try $0.data(as: Membership.self)
            }

            let activeUserIds = Array(Set(memberships
                .filter { ($0.membershipStatus == "active") && ($0.userId != curUserId)}
                .map(\.userId)))
            
            members = try await activeUserIds.asyncMap { userId in
                let snapshot = try await Firestore.app
                    .collection("users")
                    .document(userId)
                    .getDocument()

                guard snapshot.exists else {
                    throw GroupDetailsViewModelError.missingUser(userId)
                }

                return try snapshot.data(as: UserProfile.self)
            }
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return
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
            let membershipSnapshot = try await Firestore.app
                .collection("membership")
                .whereField("user_id", isEqualTo: userId)
                .whereField("group_id", isEqualTo: groupId)
                .getDocuments()
            
            guard let membershipDocument = membershipSnapshot.documents.first else {
                isSaving = false
                leaveErrorMessage = "The group was not found"
                return false
            }
            
            let curMember = try membershipDocument.data(as: Membership.self)
            
            // Delete this user's membership with the group
            try await membershipDocument.reference.delete()
            
            if curMember.role == "owner" {
                // Remaining memberships (active members and pending invites)
                let remainingSnapshot = try await Firestore.app
                    .collection("membership")
                    .whereField("group_id", isEqualTo: groupId)
                    .getDocuments()
                
                let remaining = remainingSnapshot.documents.compactMap { document in
                    (try? document.data(as: Membership.self)).map { (document, $0) }
                }
                
                // The first person to join (earliest joined_at among active members) becomes owner
                let nextOwner = remaining
                    .filter { $0.1.membershipStatus == "active" }
                    .min { ($0.1.joinedAt ?? .distantFuture) < ($1.1.joinedAt ?? .distantFuture) }
                
                if let nextOwner {
                    try await nextOwner.0.reference.updateData(["role": "owner"])
                } else {
                    // Nobody active is left: clear outstanding invites and remove the group
                    for document in remainingSnapshot.documents {
                        try await document.reference.delete()
                    }
                    try await Firestore.app.collection("groups").document(groupId).delete()
                }
            }
            
            isSaving = false
            return true
        } catch {
            isSaving = false
            leaveErrorMessage = error.localizedDescription
            return false
        }
    }
    
    /// Stamps when this user opened the group so the home list can show recent groups first.
    func markOpened(groupId: String?, userId: String?) async {
        guard let groupId, let userId else { return }
        do {
            let snapshot = try await Firestore.app
                .collection("membership")
                .whereField("user_id", isEqualTo: userId)
                .whereField("group_id", isEqualTo: groupId)
                .getDocuments()
            for document in snapshot.documents {
                try await document.reference.updateData(["last_opened_at": Date()])
            }
        } catch {
            // Not critical: the group just won't move to the top of the list.
        }
    }
    
    private enum GroupDetailsViewModelError: LocalizedError {
        case missingUser(String)
    
        var errorDescription: String? {
            switch self {
            case .missingUser(let userId):
                return "The user \(userId) could not be found."
            }
        }
    }
}
