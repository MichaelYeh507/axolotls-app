import Foundation
import Testing
@testable import Axolotls

@MainActor
struct GroupsViewModelTests {
    @Test func loadGroupsWithNoMembershipsReturnsEmptyList() async {
        let store = MockGroupsStore()
        let viewModel = GroupsViewModel(store: store)
        let currentDateBeforeLoad = viewModel.currentDate

        await viewModel.loadGroups(for: "user-1")

        #expect(store.membershipFetchUserIds == ["user-1"])
        #expect(store.groupFetchIds.isEmpty)
        #expect(viewModel.groups.isEmpty)
        #expect(!viewModel.isLoading)
        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.currentDate >= currentDateBeforeLoad)
    }

    @Test func loadGroupsFiltersMembershipsDeduplicatesAndSortsByActivity() async {
        let tieDate = Date(timeIntervalSince1970: 2_000)
        let memberships = [
            makeMembership(groupId: "recent", lastOpened: Date(timeIntervalSince1970: 1_000)),
            makeMembership(groupId: "recent", lastOpened: Date(timeIntervalSince1970: 3_000)),
            makeMembership(groupId: "recent", lastOpened: Date(timeIntervalSince1970: 2_000)),
            makeMembership(groupId: "equal-b", lastOpened: tieDate),
            makeMembership(groupId: "equal-a", lastOpened: tieDate),
            makeMembership(groupId: "older", lastOpened: Date(timeIntervalSince1970: 1_000)),
            makeMembership(groupId: "none-z"),
            makeMembership(groupId: "none-a"),
            makeMembership(groupId: "inactive-only", status: "pending", lastOpened: Date())
        ]
        let groups = [
            makeGroup(id: "recent", name: "Recent"),
            makeGroup(id: "equal-b", name: "Equal B"),
            makeGroup(id: "equal-a", name: "Equal A"),
            makeGroup(id: "older", name: "Older"),
            makeGroup(id: "none-z", name: "No activity Z"),
            makeGroup(id: "none-a", name: "No activity A"),
            makeGroup(id: "inactive-only", name: "Inactive")
        ]
        let store = MockGroupsStore(memberships: memberships, groups: groups)
        let viewModel = GroupsViewModel(store: store)

        await viewModel.loadGroups(for: "user-1")

        #expect(viewModel.groups.map(\.id) == [
            "recent", "equal-a", "equal-b", "older", "none-a", "none-z"
        ])
        #expect(store.membershipFetchUserIds == ["user-1"])
        #expect(Set(store.groupFetchIds) == Set([
            "recent", "equal-a", "equal-b", "older", "none-a", "none-z"
        ]))
        #expect(!viewModel.isLoading)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func upcomingGroupsOnlyIncludesGroupsAfterCurrentDate() async {
        let store = MockGroupsStore(
            memberships: [makeMembership(groupId: "past"), makeMembership(groupId: "future")],
            groups: [
                makeGroup(id: "past", name: "Past", revealAt: Date().addingTimeInterval(-60)),
                makeGroup(id: "future", name: "Future", revealAt: Date().addingTimeInterval(3_600))
            ]
        )
        let viewModel = GroupsViewModel(store: store)

        await viewModel.loadGroups(for: "user-1")

        #expect(viewModel.upcomingGroups.map(\.id) == ["future"])
    }

    @Test func loadGroupsSurfacesMembershipFetchErrorsAndClearsExistingGroups() async {
        let store = MockGroupsStore(membershipError: mockError("Membership lookup failed"))
        let viewModel = GroupsViewModel(store: store)
        viewModel.groups = [makeGroup(id: "old-group", name: "Old")]

        await viewModel.loadGroups(for: "user-1")

        #expect(viewModel.groups.isEmpty)
        #expect(!viewModel.isLoading)
        #expect(viewModel.errorMessage == "Membership lookup failed")
    }

    @Test func loadGroupsSkipsMembershipsWhoseGroupIsGone() async {
        let store = MockGroupsStore(
            memberships: [makeMembership(groupId: "missing-group"), makeMembership(groupId: "kept")],
            groups: [makeGroup(id: "kept", name: "Kept")]
        )
        let viewModel = GroupsViewModel(store: store)
        viewModel.groups = [makeGroup(id: "old-group", name: "Old")]

        await viewModel.loadGroups(for: "user-1")

        #expect(Set(store.groupFetchIds) == Set(["missing-group", "kept"]))
        #expect(viewModel.groups.map(\.id) == ["kept"])
        #expect(!viewModel.isLoading)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func loadGroupsSurfacesGroupFetchErrors() async {
        let store = MockGroupsStore(
            memberships: [makeMembership(groupId: "group-1")],
            groupErrors: ["group-1": mockError("Group lookup failed")]
        )
        let viewModel = GroupsViewModel(store: store)

        await viewModel.loadGroups(for: "user-1")

        #expect(viewModel.groups.isEmpty)
        #expect(!viewModel.isLoading)
        #expect(viewModel.errorMessage == "Group lookup failed")
    }

    @Test func initialLoadShowsLoadingWhileMembershipsAreFetched() async {
        let gate = FetchGate()
        let viewModel = GroupsViewModel(store: MockGroupsStore(gate: gate))

        let loadTask = Task { await viewModel.loadGroups(for: "user-1") }
        await gate.waitUntilStarted()

        #expect(viewModel.isLoading)
        await gate.release()
        await loadTask.value
        #expect(!viewModel.isLoading)
    }

    @Test func refreshingExistingGroupsDoesNotShowLoadingIndicator() async {
        let gate = FetchGate()
        let viewModel = GroupsViewModel(store: MockGroupsStore(gate: gate))
        viewModel.groups = [makeGroup(id: "existing", name: "Existing")]

        let loadTask = Task { await viewModel.loadGroups(for: "user-1") }
        await gate.waitUntilStarted()

        #expect(!viewModel.isLoading)
        #expect(viewModel.groups.map(\.id) == ["existing"])
        await gate.release()
        await loadTask.value
    }

    private func makeMembership(
        groupId: String,
        status: String = "active",
        lastOpened: Date? = nil
    ) -> Membership {
        Membership(
            userId: "user-1",
            groupId: groupId,
            role: "member",
            membershipStatus: status,
            joinedAt: nil,
            lastOpened: lastOpened
        )
    }

    private func makeGroup(
        id: String,
        name: String,
        revealAt: Date = Date(timeIntervalSince1970: 5_000)
    ) -> Group {
        Group(
            id: id,
            name: name,
            description: "",
            mode: "party",
            createdAt: Date(timeIntervalSince1970: 1_000),
            revealAt: revealAt,
            joinCode: "ABC234"
        )
    }

    private func mockError(_ message: String) -> NSError {
        NSError(
            domain: "GroupsViewModelTests",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: message]
        )
    }
}

private final class MockGroupsStore: GroupsStore {
    private let memberships: [Membership]
    private let groups: [String: Group]
    private let membershipError: Error?
    private let groupErrors: [String: Error]
    private let gate: FetchGate?
    private(set) var membershipFetchUserIds: [String] = []
    private(set) var groupFetchIds: [String] = []

    init(
        memberships: [Membership] = [],
        groups: [Group] = [],
        membershipError: Error? = nil,
        groupErrors: [String: Error] = [:],
        gate: FetchGate? = nil
    ) {
        self.memberships = memberships
        self.groups = Dictionary(uniqueKeysWithValues: groups.compactMap { group in
            group.id.map { ($0, group) }
        })
        self.membershipError = membershipError
        self.groupErrors = groupErrors
        self.gate = gate
    }

    func fetchMemberships(userId: String) async throws -> [Membership] {
        membershipFetchUserIds.append(userId)
        if let gate {
            await gate.pause()
        }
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

private actor FetchGate {
    private var started = false
    private var startContinuation: CheckedContinuation<Void, Never>?
    private var releaseContinuation: CheckedContinuation<Void, Never>?

    func pause() async {
        started = true
        startContinuation?.resume()
        startContinuation = nil
        await withCheckedContinuation { continuation in
            releaseContinuation = continuation
        }
    }

    func waitUntilStarted() async {
        guard !started else { return }
        await withCheckedContinuation { continuation in
            startContinuation = continuation
        }
    }

    func release() {
        releaseContinuation?.resume()
        releaseContinuation = nil
    }
}
