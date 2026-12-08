//
//  EditGroupViewModel.swift
//  Axolotls
//
//  Created by Stephanie Reed on 11/5/26.
//

import Foundation
import Observation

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
    
    init(
        group: Group,
        store: EditGroupStore? = nil,
        saveGroup: ((Group) throws -> Void)? = nil
    ) {
        self.group = group
        self.name = group.name
        self.description = group.description
        // Groups from before modes may have none saved; the picker shows them as Party,
        // so save Party too. Known modes (including the playground's "vacation") stay as they are.
        self.mode = GroupMode(stored: group.mode) == nil ? GroupMode.party.rawValue : group.mode
        self.revealAt = group.revealAt

        if let saveGroup {
            saveGroupOperation = saveGroup
        } else {
            let store = store ?? FirestoreEditGroupStore()
            saveGroupOperation = { group in
                try store.saveGroup(group)
            }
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

}
