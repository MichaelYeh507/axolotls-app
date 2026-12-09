import Foundation
import FirebaseFirestore

protocol GroupInviteStore {
    func fetchFriends(for userId: String, excluding memberIds: [String]) async throws -> [UserProfile]
    func addMembership(_ membership: Membership) throws
}

final class FirestoreGroupInviteStore: GroupInviteStore {
    func fetchFriends(for userId: String, excluding memberIds: [String]) async throws -> [UserProfile] {
        let friendsSnapshot = try await Firestore.app
            .collection("friends")
            .whereFilter(Filter.orFilter([
                Filter.whereField("user_id1", isEqualTo: userId),
                Filter.whereField("user_id2", isEqualTo: userId)
            ]))
            .getDocuments()

        let friendRecords = try friendsSnapshot.documents.map {
            try $0.data(as: Friend.self)
        }

        let friendUserIds = Array(Set(friendRecords
            .filter { !memberIds.contains($0.userId1) && !memberIds.contains($0.userId2) }
            .map { $0.userId1 == userId ? $0.userId2 : $0.userId1 }))

        // A friend who has deleted their account has no profile left; leave them out.
        return try await friendUserIds.asyncCompactMap { friendUserId -> UserProfile? in
            let snapshot = try await Firestore.app
                .collection("users")
                .document(friendUserId)
                .getDocument()

            guard snapshot.exists else {
                return nil
            }

            return try snapshot.data(as: UserProfile.self)
        }
    }

    func addMembership(_ membership: Membership) throws {
        try Firestore.app
            .collection("membership")
            .addDocument(from: membership)
    }
}
