import FirebaseFirestore

protocol NewGroupStore {
    func joinCodeExists(_ code: String) async throws -> Bool
    func createGroup(_ group: Group) throws -> String
    func createMembership(_ membership: Membership) throws
}

final class FirestoreNewGroupStore: NewGroupStore {
    func joinCodeExists(_ code: String) async throws -> Bool {
        let snapshot = try await Firestore.app
            .collection("groups")
            .whereField("join_code", isEqualTo: code)
            .getDocuments()

        return !snapshot.documents.isEmpty
    }

    func createGroup(_ group: Group) throws -> String {
        try Firestore.app
            .collection("groups")
            .addDocument(from: group)
            .documentID
    }

    func createMembership(_ membership: Membership) throws {
        try Firestore.app
            .collection("membership")
            .addDocument(from: membership)
    }
}
