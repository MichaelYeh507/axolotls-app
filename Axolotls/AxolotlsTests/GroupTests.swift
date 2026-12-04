//
//  GroupTests.swift
//  Axolotls
//
//  Created by Stephanie Reed on 11/8/26.
//

import Foundation
import Testing
@testable import Axolotls

@MainActor
struct GroupTests {

    @Test func groupStoresItsFields() {
        let createdAt = Date(timeIntervalSince1970: 1_000)
        let revealAt = Date(timeIntervalSince1970: 2_000)

        let group = Group(
            id: "group-1",
            name: "Axolotls",
            description: "A test group",
            mode: "party",
            createdAt: createdAt,
            revealAt: revealAt,
            joinCode: "ABC234"
        )

        #expect(group.id == "group-1")
        #expect(group.name == "Axolotls")
        #expect(group.description == "A test group")
        #expect(group.mode == "party")
        #expect(group.createdAt == createdAt)
        #expect(group.revealAt == revealAt)
        #expect(group.joinCode == "ABC234")
    }

    @Test func newGroupValidationRequiresNonWhitespaceName() {
        let viewModel = NewGroupViewModel()

        #expect(viewModel.isValid == false)

        viewModel.name = "   "
        #expect(viewModel.isValid == false)

        viewModel.name = "  Axolotls  "
        #expect(viewModel.isValid)
    }

    @Test func editGroupValidationRequiresNonWhitespaceName() {
        let viewModel = EditGroupViewModel(group: makeGroup())

        viewModel.name = "   "
        #expect(viewModel.isValid == false)

        viewModel.name = "  Updated group  "
        #expect(viewModel.isValid)
    }

    @Test func joinGroupCreatesActiveMembershipThroughMockStore() async {
        var addedMembership: Membership?
        let viewModel = JoinGroupViewModel(
            findGroupID: { _ in "group-1" },
            membershipExists: { _, _ in false },
            addMembership: { addedMembership = $0 }
        )

        let didJoin = await viewModel.joinGroup(joinCode: "ABC234", userId: "user-1")

        #expect(didJoin)
        #expect(addedMembership?.userId == "user-1")
        #expect(addedMembership?.groupId == "group-1")
        #expect(addedMembership?.role == "member")
        #expect(addedMembership?.membershipStatus == "active")
        #expect(viewModel.isSaving == false)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func joinGroupSurfacesMockStoreErrors() async {
        let viewModel = JoinGroupViewModel(
            findGroupID: { _ in throw mockError("Group lookup failed") },
            membershipExists: { _, _ in false },
            addMembership: { _ in }
        )

        let didJoin = await viewModel.joinGroup(joinCode: "ABC234", userId: "user-1")

        #expect(didJoin == false)
        #expect(viewModel.isSaving == false)
        #expect(viewModel.errorMessage == "Group lookup failed")
    }

    @Test func editGroupSavesTrimmedValuesThroughMockStore() async {
        var savedGroup: Group?
        let viewModel = EditGroupViewModel(group: makeGroup(), saveGroup: { savedGroup = $0 })
        viewModel.name = "  New name  "
        viewModel.description = "  New description  "

        let updatedGroup = await viewModel.saveChanges()

        #expect(updatedGroup?.name == "New name")
        #expect(updatedGroup?.description == "New description")
        #expect(savedGroup?.name == "New name")
        #expect(savedGroup?.description == "New description")
        #expect(viewModel.isSaving == false)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func editGroupSurfacesMockStoreErrors() async {
        let viewModel = EditGroupViewModel(group: makeGroup(), saveGroup: { _ in
            throw mockError("Group save failed")
        })

        let updatedGroup = await viewModel.saveChanges()

        #expect(updatedGroup == nil)
        #expect(viewModel.isSaving == false)
        #expect(viewModel.errorMessage == "Group save failed")
    }

    @Test func generatedJoinCodeUsesRequestedLengthAndAllowedCharacters() {
        let viewModel = NewGroupViewModel()
        let allowedCharacters = Set("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")

        let code = viewModel.generateJoinCode(length: 32)

        #expect(code.count == 32)
        #expect(code.allSatisfy { allowedCharacters.contains($0) })
    }

    @Test func loadGroupsWithoutUserClearsState() async {
        let viewModel = GroupsViewModel()
        viewModel.groups = [makeGroup()]
        viewModel.isLoading = true
        viewModel.errorMessage = "previous error"

        await viewModel.loadGroups(for: nil)

        #expect(viewModel.groups.isEmpty)
        #expect(viewModel.isLoading == false)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func loadMembersRequiresSignedInUser() async {
        let viewModel = GroupDetailsViewModel()

        await viewModel.loadMembers(groupId: "group-1", curUserId: nil)

        #expect(viewModel.members.isEmpty)
        #expect(viewModel.isLoading == false)
        #expect(viewModel.errorMessage == "You must be signed in to view group details")
    }

    @Test func loadMembersRequiresSelectedGroup() async {
        let viewModel = GroupDetailsViewModel(store: MockGroupDetailsStore())
        viewModel.members = [makeUser(id: "member-1")]

        await viewModel.loadMembers(groupId: nil, curUserId: "user-1")

        #expect(viewModel.members.isEmpty)
        #expect(viewModel.isLoading == false)
        #expect(viewModel.errorMessage == "You must select a group to view it's details")
    }

    @Test func loadMembersSurfacesMockStoreErrors() async {
        let store = MockGroupDetailsStore()
        store.fetchMembersError = mockError("Member lookup failed")
        let viewModel = GroupDetailsViewModel(store: store)

        await viewModel.loadMembers(groupId: "group-1", curUserId: "user-1")

        #expect(viewModel.members.isEmpty)
        #expect(viewModel.isLoading == false)
        #expect(viewModel.errorMessage == "Member lookup failed")
    }

    @Test func loadMembersUsesMockStore() async {
        let member = makeUser(id: "member-1")
        let store = MockGroupDetailsStore()
        store.members = [member]
        let viewModel = GroupDetailsViewModel(store: store)

        await viewModel.loadMembers(groupId: "group-1", curUserId: "user-1")

        #expect(viewModel.members == [member])
        #expect(store.fetchMembersCall?.groupId == "group-1")
        #expect(store.fetchMembersCall?.excludingUserId == "user-1")
        #expect(viewModel.isLoading == false)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func markOpenedSurfacesMockStoreErrors() async {
        let store = MockGroupDetailsStore()
        store.markOpenedError = mockError("Activity update failed")
        let viewModel = GroupDetailsViewModel(store: store)

        await viewModel.markOpened(groupId: "group-1", userId: "user-1")

        #expect(viewModel.lastOpenedErrorMessage == "Activity update failed")
    }

    @Test func markOpenedUsesMockStore() async {
        let store = MockGroupDetailsStore()
        let viewModel = GroupDetailsViewModel(store: store)
        viewModel.lastOpenedErrorMessage = "previous error"

        await viewModel.markOpened(groupId: "group-1", userId: "user-1")

        #expect(store.markOpenedCall?.groupId == "group-1")
        #expect(store.markOpenedCall?.userId == "user-1")
        #expect(viewModel.lastOpenedErrorMessage == nil)
    }

    @Test func markOpenedRequiresUserAndGroup() async {
        let viewModel = GroupDetailsViewModel(store: MockGroupDetailsStore())

        await viewModel.markOpened(groupId: "group-1", userId: nil)
        #expect(viewModel.lastOpenedErrorMessage == "You must be signed in to update group activity")

        await viewModel.markOpened(groupId: nil, userId: "user-1")
        #expect(viewModel.lastOpenedErrorMessage == "You must select a group to update its activity")
    }

    @Test func leaveGroupSurfacesMockStoreErrors() async {
        let store = MockGroupDetailsStore()
        store.leaveGroupError = mockError("Leave operation failed")
        let viewModel = GroupDetailsViewModel(store: store)

        let didLeave = await viewModel.leaveGroup(groupId: "group-1", userId: "user-1")

        #expect(didLeave == false)
        #expect(viewModel.isSaving == false)
        #expect(viewModel.leaveErrorMessage == "Leave operation failed")
    }

    @Test func leaveGroupUsesMockStoreAndClearsErrors() async {
        let store = MockGroupDetailsStore()
        let viewModel = GroupDetailsViewModel(store: store)
        viewModel.leaveErrorMessage = "previous error"

        let didLeave = await viewModel.leaveGroup(groupId: "group-1", userId: "user-1")

        #expect(didLeave)
        #expect(store.leaveGroupCall?.groupId == "group-1")
        #expect(store.leaveGroupCall?.userId == "user-1")
        #expect(viewModel.isSaving == false)
        #expect(viewModel.leaveErrorMessage == nil)
    }

    @Test func leaveGroupRequiresUserAndGroup() async {
        let viewModel = GroupDetailsViewModel(store: MockGroupDetailsStore())

        let withoutUser = await viewModel.leaveGroup(groupId: "group-1", userId: nil)
        #expect(withoutUser == false)
        #expect(viewModel.leaveErrorMessage == "You must be signed in to leave a group")

        let withoutGroup = await viewModel.leaveGroup(groupId: nil, userId: "user-1")
        #expect(withoutGroup == false)
        #expect(viewModel.leaveErrorMessage == "You must select a group to leave it")
        #expect(viewModel.isSaving == false)
    }

    @Test func leaveGroupWithoutMembershipReportsNotFound() async {
        let store = MockGroupDetailsStore()
        store.leaveResult = false
        let viewModel = GroupDetailsViewModel(store: store)

        let didLeave = await viewModel.leaveGroup(groupId: "group-1", userId: "user-1")

        #expect(didLeave == false)
        #expect(viewModel.isSaving == false)
        #expect(viewModel.leaveErrorMessage == "The group was not found")
    }

    @Test func asyncMapPreservesOrder() async throws {
        let values = try await [1, 2, 3].asyncMap { value in
            value * 2
        }

        #expect(values == [2, 4, 6])
    }

    private func makeGroup() -> Group {
        Group(
            id: "group-1",
            name: "Axolotls",
            description: "A test group",
            mode: "party",
            createdAt: Date(timeIntervalSince1970: 1_000),
            revealAt: Date(timeIntervalSince1970: 2_000),
            joinCode: "ABC234"
        )
    }

    private func makeUser(id: String) -> UserProfile {
        UserProfile(
            id: id,
            username: "test-user",
            displayName: "Test User",
            createdAt: Date(timeIntervalSince1970: 1_000),
            notificationPreferences: .default
        )
    }

    private func mockError(_ message: String) -> NSError {
        NSError(
            domain: "GroupTests",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: message]
        )
    }

}

private final class MockGroupDetailsStore: GroupDetailsStore {
    var members: [UserProfile] = []
    var fetchMembersError: Error?
    var markOpenedError: Error?
    var leaveGroupError: Error?
    var leaveResult = true

    private(set) var fetchMembersCall: (groupId: String, excludingUserId: String)?
    private(set) var markOpenedCall: (groupId: String, userId: String)?
    private(set) var leaveGroupCall: (groupId: String, userId: String)?

    func fetchMembers(groupId: String, excluding userId: String) async throws -> [UserProfile] {
        fetchMembersCall = (groupId, userId)
        if let fetchMembersError {
            throw fetchMembersError
        }
        return members
    }

    func markOpened(groupId: String, userId: String) async throws {
        markOpenedCall = (groupId, userId)
        if let markOpenedError {
            throw markOpenedError
        }
    }

    func leaveGroup(groupId: String, userId: String) async throws -> Bool {
        leaveGroupCall = (groupId, userId)
        if let leaveGroupError {
            throw leaveGroupError
        }
        return leaveResult
    }
}
