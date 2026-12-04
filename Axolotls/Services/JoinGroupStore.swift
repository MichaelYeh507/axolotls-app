import FirebaseFirestore

protocol JoinGroupStore {
    func findGroupID(joinCode: String) async throws -> String?
    func membershipExists(userId: String, groupId: String) async throws -> Bool
    func addMembership(_ membership: Membership) throws
}

final class FirestoreJoinGroupStore: JoinGroupStore {
    typealias QueryFilter = (field: String, value: String)
    typealias QueryDocumentIDs = (String, [QueryFilter]) async throws -> [String]
    typealias AddMembership = (Membership) throws -> Void

    private let queryDocumentIDs: QueryDocumentIDs
    private let writeMembership: AddMembership

    init(
        queryDocumentIDs: QueryDocumentIDs? = nil,
        writeMembership: AddMembership? = nil
    ) {
        self.queryDocumentIDs = queryDocumentIDs ?? { collection, filters in
            var query: FirebaseFirestore.Query = Firestore.app.collection(collection)
            for filter in filters {
                query = query.whereField(filter.field, isEqualTo: filter.value)
            }
            let snapshot = try await query.getDocuments()
            return snapshot.documents.map(\.documentID)
        }
        self.writeMembership = writeMembership ?? { membership in
            try Firestore.app
                .collection("membership")
                .addDocument(from: membership)
        }
    }

    func findGroupID(joinCode: String) async throws -> String? {
        try await queryDocumentIDs("groups", [("join_code", joinCode)]).first
    }

    func membershipExists(userId: String, groupId: String) async throws -> Bool {
        let documentIDs = try await queryDocumentIDs("membership", [
            ("user_id", userId),
            ("group_id", groupId)
        ])
        return !documentIDs.isEmpty
    }

    func addMembership(_ membership: Membership) throws {
        try writeMembership(membership)
    }
}
