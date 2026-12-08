import Foundation
import Testing
@testable import Axolotls

@MainActor
struct RootViewModelTests {
    @Test func loadPendingWithoutUserClearsStateWithoutFetching() async {
        let store = MockRootGroupsStore()
        let viewModel = RootViewModel(store: store)
        viewModel.pending = [makeGroup(id: "existing")]
        viewModel.isLoading = true
        viewModel.errorMessage = "Previous error"

        await viewModel.loadPending(for: nil)

        #expect(viewModel.pending.isEmpty)
        #expect(!viewModel.isLoading)
        #expect(viewModel.errorMessage == nil)
        #expect(store.membershipFetchUserIds.isEmpty)
        #expect(store.groupFetchIds.isEmpty)
    }

    @Test func loadPendingFetchesOnlyUniquePendingGroups() async {
        let memberships = [
            makeMembership(groupId: "pending-1", status: "pending"),
            makeMembership(groupId: "pending-1", status: "pending"),
            makeMembership(groupId: "pending-2", status: "pending"),
            makeMembership(groupId: "active", status: "active")
        ]
        let groups = [
            makeGroup(id: "pending-1"),
            makeGroup(id: "pending-2"),
            makeGroup(id: "active")
        ]
        let store = MockRootGroupsStore(memberships: memberships, groups: groups)
        let viewModel = RootViewModel(store: store)

        await viewModel.loadPending(for: "user-1")

        #expect(store.membershipFetchUserIds == ["user-1"])
        #expect(Set(store.groupFetchIds) == Set(["pending-1", "pending-2"]))
        #expect(Set(viewModel.pending.compactMap(\.id)) == Set(["pending-1", "pending-2"]))
        #expect(!viewModel.isLoading)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func loadPendingWithNoPendingMembershipsReturnsEmptyList() async {
        let store = MockRootGroupsStore(
            memberships: [makeMembership(groupId: "active", status: "active")]
        )
        let viewModel = RootViewModel(store: store)

        await viewModel.loadPending(for: "user-1")

        #expect(viewModel.pending.isEmpty)
        #expect(store.groupFetchIds.isEmpty)
        #expect(!viewModel.isLoading)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func loadPendingSkipsInvitesWhoseGroupIsGone() async {
        let store = MockRootGroupsStore(
            memberships: [
                makeMembership(groupId: "missing", status: "pending"),
                makeMembership(groupId: "kept", status: "pending")
            ],
            groups: [makeGroup(id: "kept")]
        )
        let viewModel = RootViewModel(store: store)
        viewModel.pending = [makeGroup(id: "existing")]

        await viewModel.loadPending(for: "user-1")

        #expect(Set(store.groupFetchIds) == Set(["missing", "kept"]))
        #expect(viewModel.pending.compactMap(\.id) == ["kept"])
        #expect(!viewModel.isLoading)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func loadPendingReportsMembershipFetchErrors() async {
        let viewModel = RootViewModel(
            store: MockRootGroupsStore(membershipError: mockError("Membership lookup failed"))
        )

        await viewModel.loadPending(for: "user-1")

        #expect(viewModel.pending.isEmpty)
        #expect(!viewModel.isLoading)
        #expect(viewModel.errorMessage == "Membership lookup failed")
    }

    @Test func loadPendingReportsGroupFetchErrors() async {
        let store = MockRootGroupsStore(
            memberships: [makeMembership(groupId: "group-1", status: "pending")],
            groupErrors: ["group-1": mockError("Group lookup failed")]
        )
        let viewModel = RootViewModel(store: store)

        await viewModel.loadPending(for: "user-1")

        #expect(viewModel.pending.isEmpty)
        #expect(!viewModel.isLoading)
        #expect(viewModel.errorMessage == "Group lookup failed")
    }

    private func makeMembership(groupId: String, status: String) -> Membership {
        Membership(
            userId: "user-1",
            groupId: groupId,
            role: "member",
            membershipStatus: status,
            joinedAt: nil
        )
    }

    private func makeGroup(id: String) -> Group {
        Group(
            id: id,
            name: id,
            description: "",
            mode: "party",
            createdAt: Date(timeIntervalSince1970: 1_000),
            revealAt: Date(timeIntervalSince1970: 2_000),
            joinCode: "ABC234"
        )
    }

    private func mockError(_ message: String) -> NSError {
        NSError(
            domain: "RootViewModelTests",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: message]
        )
    }
}

private final class MockRootGroupsStore: GroupsStore {
    private let memberships: [Membership]
    private let groups: [String: Group]
    private let membershipError: Error?
    private let groupErrors: [String: Error]
    private(set) var membershipFetchUserIds: [String] = []
    private(set) var groupFetchIds: [String] = []

    init(
        memberships: [Membership] = [],
        groups: [Group] = [],
        membershipError: Error? = nil,
        groupErrors: [String: Error] = [:]
    ) {
        self.memberships = memberships
        self.groups = Dictionary(uniqueKeysWithValues: groups.compactMap { group in
            group.id.map { ($0, group) }
        })
        self.membershipError = membershipError
        self.groupErrors = groupErrors
    }

    func fetchMemberships(userId: String) async throws -> [Membership] {
        membershipFetchUserIds.append(userId)
        if let membershipError {
            throw membershipError
        }
        return memberships
    }

    func fetchGroup(id: String) async throws -> Group? {
        groupFetchIds.append(id)
        if let error = groupErrors[id] {
            throw error
        }
        return groups[id]
    }
}
