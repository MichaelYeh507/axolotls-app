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

    @ObservationIgnored
    private let fetchMembers: (String, String) async throws -> [UserProfile]
    @ObservationIgnored
    private let leaveGroupOperation: (String, String) async throws -> Bool

    init() {
        fetchMembers = { groupId, curUserId in
            try await Self.fetchMembers(groupId: groupId, excluding: curUserId)
        }
        leaveGroupOperation = { groupId, userId in
            try await Self.performLeaveGroup(groupId: groupId, userId: userId)
        }
    }

    init(
        fetchMembers: @escaping (String, String) async throws -> [UserProfile],
        leaveGroup: @escaping (String, String) async throws -> Bool
    ) {
        self.fetchMembers = fetchMembers
        leaveGroupOperation = leaveGroup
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
            members = try await fetchMembers(groupId, curUserId)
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
            let didLeave = try await leaveGroupOperation(groupId, userId)
            isSaving = false

            if !didLeave {
                errorMessage = "The group was not found"
                return false
            }

            return true
        } catch {
            isSaving = false
            leaveErrorMessage = error.localizedDescription
            return false
        }
    }

    private static func fetchMembers(
        groupId: String,
        excluding curUserId: String
    ) async throws -> [UserProfile] {
        let membershipSnapshot = try await Firestore.app
            .collection("membership")
            .whereField("group_id", isEqualTo: groupId)
            .getDocuments()

        let memberships = try membershipSnapshot.documents.map {
            try $0.data(as: Membership.self)
        }

        let activeUserIds = Array(Set(memberships
            .filter { $0.membershipStatus == "active" && $0.userId != curUserId }
            .map(\.userId)))

        return try await activeUserIds.asyncMap { userId in
            let snapshot = try await Firestore.app
                .collection("users")
                .document(userId)
                .getDocument()

            guard snapshot.exists else {
                throw GroupDetailsViewModelError.missingUser(userId)
            }

            return try snapshot.data(as: UserProfile.self)
        }
    }

    private static func performLeaveGroup(groupId: String, userId: String) async throws -> Bool {
        let membershipSnapshot = try await Firestore.app
            .collection("membership")
            .whereField("user_id", isEqualTo: userId)
            .whereField("group_id", isEqualTo: groupId)
            .getDocuments()

        guard let membershipDocument = membershipSnapshot.documents.first else {
            return false
        }

        let curMember = try membershipDocument.data(as: Membership.self)

        try await membershipDocument.reference.delete()

        if curMember.role == "owner" {
            let otherMembershipsSnapshot = try await Firestore.app
                .collection("membership")
                .whereField("group_id", isEqualTo: groupId)
                .order(by: "joined_at", descending: false)
                .getDocuments()

            if otherMembershipsSnapshot.documents.isEmpty {
                try await Firestore.app.collection("groups").document(groupId).delete()
            } else {
                let oldestMember = otherMembershipsSnapshot.documents[0]

                try await oldestMember.reference.updateData([
                    "role": "owner",
                ])
            }
        }

        return true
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
