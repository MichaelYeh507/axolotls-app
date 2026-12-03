//
//  GroupViewModel.swift
//  Axolotls
//
//  Created by Stephanie Reed on 11/5/26.
//

import Foundation
import Observation
import FirebaseFirestore

@Observable
final class EditGroupViewModel {
    
    // MARK: Fields
    let group: Group
    
    var name: String
    var description: String
    var mode: String
    var revealAt: Date
    
    var isSaving = false
    var errorMessage: String?

    @ObservationIgnored
    private let saveGroupOperation: (Group) throws -> Void
    
    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
    }
    
    init(group: Group, saveGroup: ((Group) throws -> Void)? = nil) {
        self.group = group
        self.name = group.name
        self.description = group.description
        self.mode = group.mode
        self.revealAt = group.revealAt
        saveGroupOperation = saveGroup ?? { group in
            try Self.saveGroup(group)
        }
    }
    
    @MainActor
    func saveChanges() async -> Group? {
        guard let groupID = group.id else {
            errorMessage = "Missing group document ID."
            return nil
        }
        
        isSaving = true
        errorMessage = nil
        
        let updatedGroup = Group(
            id: groupID,
            name: name.trimmingCharacters(in: .whitespaces),
            description: description.trimmingCharacters(in: .whitespaces),
            mode: mode,
            createdAt: group.createdAt,
            revealAt: revealAt,
            joinCode: group.joinCode
        )
        
        do {
            try saveGroupOperation(updatedGroup)
            
            isSaving = false
            return updatedGroup
        } catch {
            isSaving = false
            self.errorMessage = error.localizedDescription
            return nil
        }
    }

    private static func saveGroup(_ group: Group) throws {
        guard let groupID = group.id else {
            throw NSError(
                domain: "EditGroupViewModel",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Missing group document ID."]
            )
        }

        try Firestore.app
            .collection("groups")
            .document(groupID)
            .setData(from: group, merge: true)
    }
}
