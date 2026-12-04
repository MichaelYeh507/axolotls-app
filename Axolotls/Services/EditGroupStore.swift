import FirebaseFirestore

protocol EditGroupStore {
    func saveGroup(_ group: Group) throws
}

final class FirestoreEditGroupStore: EditGroupStore {
    typealias SetGroupData = (String, Group, Bool) throws -> Void

    private let setGroupData: SetGroupData

    init(setGroupData: SetGroupData? = nil) {
        self.setGroupData = setGroupData ?? { groupId, group, merge in
            try Firestore.app
                .collection("groups")
                .document(groupId)
                .setData(from: group, merge: merge)
        }
    }

    func saveGroup(_ group: Group) throws {
        guard let groupId = group.id else {
            throw NSError(
                domain: "EditGroupViewModel",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Missing group document ID."]
            )
        }

        try setGroupData(groupId, group, true)
    }
}
