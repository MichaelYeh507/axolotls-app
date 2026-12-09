import Foundation
import FirebaseFirestore

protocol FriendsStore {
    func friends(forUser userId: String, status: String?) async throws -> [Friend]
    func pendingRequests(to userId: String) async throws -> [Friend]
    func memberships(forUser userId: String) async throws -> [Membership]
    func memberships(inGroup groupId: String, excluding userId: String) async throws -> [Membership]
    func userProfile(id: String) async throws -> UserProfile?
    func fetchInviter(groupId: String, curUserId: String) async throws -> UserProfile?
    func usernameClaim(username: String) async throws -> UsernameClaim?
    func addFriend(_ friend: Friend) throws
    func updateFriendRequest(from userId: String, to recipientId: String, status: String) async throws -> Bool
    func deleteFriendRequest(from userId: String, to recipientId: String) async throws -> Bool
    func deleteFriendship(between userId: String, and friendId: String) async throws -> Bool
    func updateMembership(userId: String, groupId: String, status: String) async throws -> Bool
    func deleteMembership(userId: String, groupId: String) async throws -> Bool
}

extension FriendsStore {
    func fetchInviter(groupId: String, curUserId: String) async throws -> UserProfile? {
        let memberships = try await memberships(forUser: curUserId)
        guard let inviterId = memberships.first(where: {
            $0.groupId == groupId && $0.userId == curUserId
        })?.invitedBy, !inviterId.isEmpty else {
            return nil
        }
        return try await userProfile(id: inviterId)
    }
}

final class FirestoreFriendsStore: FriendsStore {
    func friends(forUser userId: String, status: String?) async throws -> [Friend] {
        var query: Query = Firestore.app
            .collection("friends")
            .whereFilter(Filter.orFilter([
                Filter.whereField("user_id1", isEqualTo: userId),
                Filter.whereField("user_id2", isEqualTo: userId)
            ]))

        if let status {
            query = query.whereField("status", isEqualTo: status)
        }

        let snapshot = try await query.getDocuments()
        return try snapshot.documents.map { try $0.data(as: Friend.self) }
    }

    func pendingRequests(to userId: String) async throws -> [Friend] {
        let snapshot = try await Firestore.app
            .collection("friends")
            .whereField("user_id2", isEqualTo: userId)
            .whereField("status", isEqualTo: "pending")
            .getDocuments()

        return try snapshot.documents.map { try $0.data(as: Friend.self) }
    }

    func memberships(forUser userId: String) async throws -> [Membership] {
        let snapshot = try await Firestore.app
            .collection("membership")
            .whereField("user_id", isEqualTo: userId)
            .getDocuments()

        return try snapshot.documents.map { try $0.data(as: Membership.self) }
    }

    func memberships(inGroup groupId: String, excluding userId: String) async throws -> [Membership] {
        let snapshot = try await Firestore.app
            .collection("membership")
            .whereField("group_id", isEqualTo: groupId)
            .whereField("user_id", isNotEqualTo: userId)
            .getDocuments()

        return try snapshot.documents.map { try $0.data(as: Membership.self) }
    }

    func userProfile(id: String) async throws -> UserProfile? {
        let snapshot = try await Firestore.app
            .collection("users")
            .document(id)
            .getDocument()

        guard snapshot.exists else { return nil }
        return try snapshot.data(as: UserProfile.self)
    }

    func fetchInviter(groupId: String, curUserId: String) async throws -> UserProfile? {
        let snapshot = try await membershipSnapshot(userId: curUserId, groupId: groupId)
        guard let document = snapshot.documents.first else { return nil }

        let membership = try document.data(as: Membership.self)
        guard let inviterId = membership.invitedBy, !inviterId.isEmpty else { return nil }
        return try await userProfile(id: inviterId)
    }

    func usernameClaim(username: String) async throws -> UsernameClaim? {
        let snapshot = try await Firestore.app
            .collection("usernames")
            .document(username)
            .getDocument()

        guard snapshot.exists else { return nil }
        return try snapshot.data(as: UsernameClaim.self)
    }

    func addFriend(_ friend: Friend) throws {
        try Firestore.app
            .collection("friends")
            .addDocument(from: friend)
    }

    func updateFriendRequest(from userId: String, to recipientId: String, status: String) async throws -> Bool {
        let snapshot = try await Firestore.app
            .collection("friends")
            .whereField("user_id1", isEqualTo: userId)
            .whereField("user_id2", isEqualTo: recipientId)
            .getDocuments()

        guard let document = snapshot.documents.first else { return false }
        try await document.reference.updateData(["status": status])
        return true
    }

    func deleteFriendRequest(from userId: String, to recipientId: String) async throws -> Bool {
        let snapshot = try await Firestore.app
            .collection("friends")
            .whereField("user_id1", isEqualTo: userId)
            .whereField("user_id2", isEqualTo: recipientId)
            .getDocuments()

        guard let document = snapshot.documents.first else { return false }
        try await document.reference.delete()
        return true
    }

    func deleteFriendship(between userId: String, and friendId: String) async throws -> Bool {
        let friends = try await friends(forUser: userId, status: nil)
        guard let friend = friends.first(where: {
            ($0.userId1 == userId && $0.userId2 == friendId)
                || ($0.userId1 == friendId && $0.userId2 == userId)
        }), let documentId = friend.id else {
            return false
        }

        try await Firestore.app
            .collection("friends")
            .document(documentId)
            .delete()
        return true
    }

    func updateMembership(userId: String, groupId: String, status: String) async throws -> Bool {
        let snapshot = try await membershipSnapshot(userId: userId, groupId: groupId)
        guard let document = snapshot.documents.first else { return false }

        try await document.reference.updateData([
            "membership_status": status,
            "joined_at": Date()
        ])
        return true
    }

    func deleteMembership(userId: String, groupId: String) async throws -> Bool {
        let snapshot = try await membershipSnapshot(userId: userId, groupId: groupId)
        guard let document = snapshot.documents.first else { return false }

        try await document.reference.delete()
        return true
    }

    private func membershipSnapshot(userId: String, groupId: String) async throws -> QuerySnapshot {
        try await Firestore.app
            .collection("membership")
            .whereField("user_id", isEqualTo: userId)
            .whereField("group_id", isEqualTo: groupId)
            .getDocuments()
    }
}
