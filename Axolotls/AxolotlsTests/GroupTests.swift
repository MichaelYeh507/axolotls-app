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

    @Test func createGroupRequiresSignedInUser() async {
        let viewModel = NewGroupViewModel()

        let didCreate = await viewModel.createGroup(for: nil)

        #expect(didCreate == false)
        #expect(viewModel.isSaving == false)
        #expect(viewModel.errorMessage == "You must be signed in to create a group.")
    }

    @Test func editGroupValidationRequiresNonWhitespaceName() {
        let viewModel = EditGroupViewModel(group: makeGroup())

        viewModel.name = "   "
        #expect(viewModel.isValid == false)

        viewModel.name = "  Updated group  "
        #expect(viewModel.isValid)
    }

    @Test func generatedJoinCodeUsesRequestedLengthAndAllowedCharacters() {
        let viewModel = NewGroupViewModel()
        let allowedCharacters = Set("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")

        let code = viewModel.generateJoinCode(length: 32)

        #expect(code.count == 32)
        #expect(code.allSatisfy { allowedCharacters.contains($0) })
    }

    @Test func generatedJoinCodeDefaultsToSixCharacters() {
        let code = NewGroupViewModel().generateJoinCode()

        #expect(code.count == 6)
    }

    @Test func joinGroupRequiresJoinCode() async {
        let viewModel = JoinGroupViewModel()

        let didJoin = await viewModel.joinGroup(joinCode: nil, userId: "user-1")

        #expect(didJoin == false)
        #expect(viewModel.isSaving == false)
        #expect(viewModel.errorMessage == "Enter the 6-digit code to join a group.")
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

    @Test func loadGroupsFailureClearsStateAndDisplaysError() async {
        let expectedError = "The group group-1 could not be found."
        let viewModel = GroupsViewModel(fetchGroups: { _ in
            throw NSError(
                domain: "GroupTests",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: expectedError]
            )
        })
        viewModel.groups = [makeGroup()]
        viewModel.isLoading = true
        viewModel.errorMessage = "previous error"

        await viewModel.loadGroups(for: "user-1")

        #expect(viewModel.groups.isEmpty)
        #expect(viewModel.isLoading == false)
        #expect(viewModel.errorMessage == expectedError)
    }

    @Test func loadMembersRequiresSignedInUser() async {
        let viewModel = GroupDetailsViewModel()

        await viewModel.loadMembers(groupId: "group-1", curUserId: nil)

        #expect(viewModel.members.isEmpty)
        #expect(viewModel.isLoading == false)
        #expect(viewModel.errorMessage == "You must be signed in to view group details")
    }

    @Test func loadMembersRequiresSelectedGroup() async {
        let viewModel = GroupDetailsViewModel()

        await viewModel.loadMembers(groupId: nil, curUserId: "user-1")

        #expect(viewModel.members.isEmpty)
        #expect(viewModel.isLoading == false)
        #expect(viewModel.errorMessage == "You must select a group to view it's details")
    }

    @Test func loadMembersFailureStopsLoadingAndDisplaysError() async {
        let expectedError = "Membership lookup failed"
        let viewModel = GroupDetailsViewModel(
            fetchMembers: { _, _ in
                throw NSError(
                    domain: "GroupTests",
                    code: 1,
                    userInfo: [NSLocalizedDescriptionKey: expectedError]
                )
            },
            leaveGroup: { _, _ in true }
        )
        let existingMember = makeUser(id: "member-1")
        viewModel.members = [existingMember]
        viewModel.isLoading = true
        viewModel.errorMessage = "previous error"

        await viewModel.loadMembers(groupId: "group-1", curUserId: "user-1")

        #expect(viewModel.members == [existingMember])
        #expect(viewModel.isLoading == false)
        #expect(viewModel.errorMessage == expectedError)
    }

    @Test func leaveGroupRequiresSignedInUser() async {
        let viewModel = GroupDetailsViewModel()

        let didLeave = await viewModel.leaveGroup(groupId: "group-1", userId: nil)

        #expect(didLeave == false)
        #expect(viewModel.isSaving == false)
        #expect(viewModel.leaveErrorMessage == "You must be signed in to leave a group")
    }

    @Test func leaveGroupRequiresSelectedGroup() async {
        let viewModel = GroupDetailsViewModel()

        let didLeave = await viewModel.leaveGroup(groupId: nil, userId: "user-1")

        #expect(didLeave == false)
        #expect(viewModel.isSaving == false)
        #expect(viewModel.leaveErrorMessage == "You must select a group to leave it")
    }

    @Test func leaveGroupFailureStopsSavingAndDisplaysError() async {
        let expectedError = "Membership deletion failed"
        let viewModel = GroupDetailsViewModel(
            fetchMembers: { _, _ in [] },
            leaveGroup: { _, _ in
                throw NSError(
                    domain: "GroupTests",
                    code: 1,
                    userInfo: [NSLocalizedDescriptionKey: expectedError]
                )
            }
        )

        let didLeave = await viewModel.leaveGroup(groupId: "group-1", userId: "user-1")

        #expect(didLeave == false)
        #expect(viewModel.isSaving == false)
        #expect(viewModel.leaveErrorMessage == expectedError)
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

    private func makeUser(id: String?) -> UserProfile {
        UserProfile(
            id: id,
            username: "member",
            displayName: "Member",
            createdAt: Date(timeIntervalSince1970: 1_000),
            notificationPreferences: .default
        )
    }

}
