import Foundation
import Testing
@testable import Axolotls

@MainActor
struct JoinGroupViewModelTests {
    @Test func defaultInitializerStartsIdle() {
        let viewModel = JoinGroupViewModel()

        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func storeInitializerDelegatesJoinOperationsToStore() async {
        var queriedCollections: [String] = []
        var queriedFilters: [[FirestoreJoinGroupStore.QueryFilter]] = []
        var addedMembership: Membership?
        let store = FirestoreJoinGroupStore(
            queryDocumentIDs: { collection, filters in
                queriedCollections.append(collection)
                queriedFilters.append(filters)
                return collection == "groups" ? ["group-1"] : []
            },
            writeMembership: { addedMembership = $0 }
        )
        let viewModel = JoinGroupViewModel(store: store)

        let didJoin = await viewModel.joinGroup(joinCode: "ABC234", userId: "user-1")

        #expect(didJoin)
        #expect(queriedCollections == ["groups", "membership"])
        #expect(queriedFilters[0].first?.field == "join_code")
        #expect(queriedFilters[0].first?.value == "ABC234")
        #expect(queriedFilters[1].map(\.field) == ["user_id", "group_id"])
        #expect(queriedFilters[1].map(\.value) == ["user-1", "group-1"])
        #expect(addedMembership?.userId == "user-1")
        #expect(addedMembership?.groupId == "group-1")
        #expect(addedMembership?.role == "member")
        #expect(addedMembership?.membershipStatus == "active")
        #expect(addedMembership?.joinedAt != nil)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func joinGroupRequiresSignedInUser() async {
        var lookupCalled = false
        let viewModel = makeViewModel(findGroupID: { _ in
            lookupCalled = true
            return "group-1"
        })

        let didJoin = await viewModel.joinGroup(joinCode: "ABC234", userId: nil)

        #expect(!didJoin)
        #expect(!lookupCalled)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == "You must be signed in to join a group.")
    }

    @Test func joinGroupRequiresJoinCode() async {
        var lookupCalled = false
        let viewModel = makeViewModel(findGroupID: { _ in
            lookupCalled = true
            return "group-1"
        })

        let didJoin = await viewModel.joinGroup(joinCode: nil, userId: "user-1")

        #expect(!didJoin)
        #expect(!lookupCalled)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == "Enter the 6-digit code to join a group.")
    }

    @Test func joinGroupReportsUnknownCodeWithoutCheckingMembership() async {
        var membershipCheckCalled = false
        var membershipAddCalled = false
        let viewModel = makeViewModel(
            findGroupID: { _ in nil },
            membershipExists: { _, _ in
                membershipCheckCalled = true
                return false
            },
            addMembership: { _ in membershipAddCalled = true }
        )

        let didJoin = await viewModel.joinGroup(joinCode: "ABC234", userId: "user-1")

        #expect(!didJoin)
        #expect(!membershipCheckCalled)
        #expect(!membershipAddCalled)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == "No group with this code was found.")
    }

    @Test func joinGroupRejectsExistingMembership() async {
        var addedMembership: Membership?
        let viewModel = makeViewModel(
            findGroupID: { _ in "group-1" },
            membershipExists: { userId, groupId in
                #expect(userId == "user-1")
                #expect(groupId == "group-1")
                return true
            },
            addMembership: { addedMembership = $0 }
        )

        let didJoin = await viewModel.joinGroup(joinCode: "ABC234", userId: "user-1")

        #expect(!didJoin)
        #expect(addedMembership == nil)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == "Already in this group")
    }

    @Test func joinGroupSurfacesGroupLookupErrors() async {
        var membershipCheckCalled = false
        var membershipAddCalled = false
        let viewModel = makeViewModel(
            findGroupID: { _ in throw mockError("Group lookup failed") },
            membershipExists: { _, _ in
                membershipCheckCalled = true
                return false
            },
            addMembership: { _ in membershipAddCalled = true }
        )

        let didJoin = await viewModel.joinGroup(joinCode: "ABC234", userId: "user-1")

        #expect(!didJoin)
        #expect(!membershipCheckCalled)
        #expect(!membershipAddCalled)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == "Group lookup failed")
    }

    @Test func joinGroupClearsAnEarlierError() async {
        var codeExists = false
        let viewModel = makeViewModel(findGroupID: { _ in codeExists ? "group-1" : nil })

        _ = await viewModel.joinGroup(joinCode: "WRONG1", userId: "user-1")
        #expect(viewModel.errorMessage == "No group with this code was found.")

        codeExists = true
        let didJoin = await viewModel.joinGroup(joinCode: "ABC234", userId: "user-1")

        #expect(didJoin)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func joinGroupSurfacesMembershipLookupErrors() async {
        let viewModel = makeViewModel(
            findGroupID: { _ in "group-1" },
            membershipExists: { _, _ in throw mockError("Membership lookup failed") }
        )

        let didJoin = await viewModel.joinGroup(joinCode: "ABC234", userId: "user-1")

        #expect(!didJoin)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == "Membership lookup failed")
    }

    @Test func joinGroupSurfacesMembershipWriteErrors() async {
        let viewModel = makeViewModel(
            findGroupID: { _ in "group-1" },
            addMembership: { _ in throw mockError("Membership write failed") }
        )

        let didJoin = await viewModel.joinGroup(joinCode: "ABC234", userId: "user-1")

        #expect(!didJoin)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == "Membership write failed")
    }

    private func makeViewModel(
        findGroupID: @escaping (String) async throws -> String?,
        membershipExists: @escaping (String, String) async throws -> Bool = { _, _ in false },
        addMembership: @escaping (Membership) throws -> Void = { _ in }
    ) -> JoinGroupViewModel {
        JoinGroupViewModel(
            findGroupID: findGroupID,
            membershipExists: membershipExists,
            addMembership: addMembership
        )
    }

    private func mockError(_ message: String) -> NSError {
        NSError(
            domain: "JoinGroupViewModelTests",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: message]
        )
    }
}
