import FirebaseFirestore

protocol GroupsStore {
    func fetchMemberships(userId: String) async throws -> [Membership]
    func fetchGroup(id: String) async throws -> Group?
}

final class FirestoreGroupsStore: GroupsStore {
    func fetchMemberships(userId: String) async throws -> [Membership] {
        let snapshot = try await Firestore.app
            .collection("membership")
            .whereField("user_id", isEqualTo: userId)
            .getDocuments()

        return try snapshot.documents.map {
            try $0.data(as: Membership.self)
        }
    }

    func fetchGroup(id: String) async throws -> Group? {
        let snapshot = try await Firestore.app
            .collection("groups")
            .document(id)
            .getDocument()

        guard snapshot.exists else {
            return nil
        }

        return try snapshot.data(as: Group.self)
    }
}
