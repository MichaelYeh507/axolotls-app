import Foundation
import FirebaseFirestore

protocol GroupDetailsStore {
    func fetchMembers(groupId: String, excluding userId: String) async throws -> [UserProfile]
    func markOpened(groupId: String, userId: String) async throws
    func leaveGroup(groupId: String, userId: String) async throws -> Bool
}

final class FirestoreGroupDetailsStore: GroupDetailsStore {
    func fetchMembers(groupId: String, excluding curUserId: String) async throws -> [UserProfile] {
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

        // A member who has deleted their account has no profile left; leave them out.
        return try await activeUserIds.asyncCompactMap { userId -> UserProfile? in
            let snapshot = try await Firestore.app
                .collection("users")
                .document(userId)
                .getDocument()

            guard snapshot.exists else {
                return nil
            }

            return try snapshot.data(as: UserProfile.self)
        }
    }

    func markOpened(groupId: String, userId: String) async throws {
        let membershipSnapshot = try await Firestore.app
            .collection("membership")
            .whereField("user_id", isEqualTo: userId)
            .whereField("group_id", isEqualTo: groupId)
            .getDocuments()

        guard let membershipDocument = membershipSnapshot.documents.first else {
            throw GroupDetailsStoreError.missingMembership
        }

        try await membershipDocument.reference.updateData([
            "last_opened": FieldValue.serverTimestamp()
        ])
    }

    func leaveGroup(groupId: String, userId: String) async throws -> Bool {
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
            // Remaining memberships (active members and pending invites)
            let remainingSnapshot = try await Firestore.app
                .collection("membership")
                .whereField("group_id", isEqualTo: groupId)
                .getDocuments()

            let remaining = remainingSnapshot.documents.compactMap { document in
                (try? document.data(as: Membership.self)).map { (document, $0) }
            }

            // The first person to join (earliest joined_at among *active* members) becomes owner,
            // so a pending invitee is never made owner.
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

        return true
    }
}

private enum GroupDetailsStoreError: LocalizedError {
    case missingMembership

    var errorDescription: String? {
        switch self {
        case .missingMembership:
            return "Your membership in this group could not be found."
        }
    }
}
