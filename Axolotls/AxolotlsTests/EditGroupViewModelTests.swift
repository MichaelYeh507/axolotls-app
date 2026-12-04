import Foundation
import Testing
@testable import Axolotls

@MainActor
struct EditGroupViewModelTests {
    @Test func firestoreStoreSavesToGroupDocumentWithMergeEnabled() throws {
        var savedDocumentId: String?
        var savedGroup: Group?
        var mergeEnabled = false
        let store = FirestoreEditGroupStore(setGroupData: { documentId, group, merge in
            savedDocumentId = documentId
            savedGroup = group
            mergeEnabled = merge
        })
        let group = makeGroup(id: "group-1")

        try store.saveGroup(group)

        #expect(savedDocumentId == "group-1")
        #expect(savedGroup?.id == group.id)
        #expect(savedGroup?.joinCode == group.joinCode)
        #expect(mergeEnabled)
    }

    @Test func firestoreStoreRejectsGroupWithoutDocumentId() {
        var saveCalled = false
        let store = FirestoreEditGroupStore(setGroupData: { _, _, _ in saveCalled = true })

        do {
            try store.saveGroup(makeGroup(id: nil))
            Issue.record("Expected save to reject a group without an id")
        } catch {
            #expect(error.localizedDescription == "Missing group document ID.")
        }

        #expect(!saveCalled)
    }

    @Test func firestoreStorePropagatesWriteErrors() {
        let store = FirestoreEditGroupStore(setGroupData: { _, _, _ in
            throw mockError("Group write failed")
        })

        do {
            try store.saveGroup(makeGroup(id: "group-1"))
            Issue.record("Expected group write to throw")
        } catch {
            #expect(error.localizedDescription == "Group write failed")
        }
    }

    @Test func saveChangesRequiresGroupDocumentId() async {
        var saveCalled = false
        let viewModel = EditGroupViewModel(group: makeGroup(id: nil), saveGroup: { _ in
            saveCalled = true
        })

        let updatedGroup = await viewModel.saveChanges()

        #expect(updatedGroup == nil)
        #expect(!saveCalled)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == "Missing group document ID.")
    }

    @Test func saveChangesPreservesUneditedGroupFields() async {
        let original = makeGroup(id: "group-1")
        var savedGroup: Group?
        let viewModel = EditGroupViewModel(group: original, saveGroup: { savedGroup = $0 })
        viewModel.name = "  Updated name  "
        viewModel.description = "  Updated description  "
        viewModel.mode = "quiet"
        let updatedRevealAt = Date(timeIntervalSince1970: 4_000)
        viewModel.revealAt = updatedRevealAt

        let updatedGroup = await viewModel.saveChanges()

        #expect(updatedGroup?.id == original.id)
        #expect(updatedGroup?.name == "Updated name")
        #expect(updatedGroup?.description == "Updated description")
        #expect(updatedGroup?.mode == "quiet")
        #expect(updatedGroup?.createdAt == original.createdAt)
        #expect(updatedGroup?.revealAt == updatedRevealAt)
        #expect(updatedGroup?.joinCode == original.joinCode)
        #expect(savedGroup?.id == original.id)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == nil)
    }

    private func makeGroup(id: String?) -> Group {
        Group(
            id: id,
            name: "Axolotls",
            description: "A test group",
            mode: "party",
            createdAt: Date(timeIntervalSince1970: 1_000),
            revealAt: Date(timeIntervalSince1970: 2_000),
            joinCode: "ABC234"
        )
    }

    private func mockError(_ message: String) -> NSError {
        NSError(
            domain: "EditGroupViewModelTests",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: message]
        )
    }
}
