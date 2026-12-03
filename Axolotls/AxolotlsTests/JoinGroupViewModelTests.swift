import Foundation
import Testing
@testable import Axolotls

@MainActor
struct JoinGroupViewModelTests {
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
