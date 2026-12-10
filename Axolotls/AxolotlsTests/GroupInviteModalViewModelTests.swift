import Foundation
import Testing
@testable import Axolotls

@MainActor
struct GroupInviteModalViewModelTests {
    @Test func loadFriendsRequiresSignedInUserAndClearsExistingFriends() async {
        let store = MockGroupInviteStore()
        let viewModel = GroupInviteModalViewModel(store: store)
        viewModel.friends = [(makeUser(id: "old-friend"), true)]
        viewModel.isLoading = true
        viewModel.errorMessage = "previous error"

        await viewModel.loadFriends(curUserId: nil, members: [])

        #expect(viewModel.friends.isEmpty)
        #expect(!viewModel.isLoading)
        #expect(viewModel.errorMessage == "You must be signed in to view friends")
        #expect(store.fetchCall == nil)
    }

    @Test func loadFriendsUsesCurrentUserAndMemberIdsAndUnselectsResults() async {
        let first = makeUser(id: "friend-1")
        let second = makeUser(id: "friend-2")
        let store = MockGroupInviteStore(friends: [first, second])
        let viewModel = GroupInviteModalViewModel(store: store)
        viewModel.errorMessage = "previous error"
        viewModel.friends = [(makeUser(id: "old-friend"), true)]

        await viewModel.loadFriends(
            curUserId: "current-user",
            members: [makeUser(id: "member-1"), makeUser(id: nil)]
        )

        #expect(store.fetchCall?.userId == "current-user")
        #expect(store.fetchCall?.excluding == ["member-1"])
        #expect(viewModel.friends.map { $0.0.id } == ["friend-1", "friend-2"])
        #expect(viewModel.friends.allSatisfy { !$0.1 })
        #expect(!viewModel.isLoading)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func loadFriendsSurfacesStoreErrorsAndResetsLoading() async {
        let store = MockGroupInviteStore(fetchError: mockError("Friend lookup failed"))
        let viewModel = GroupInviteModalViewModel(store: store)

        await viewModel.loadFriends(curUserId: "current-user", members: [])

        #expect(!viewModel.isLoading)
        #expect(viewModel.errorMessage == "Friend lookup failed")
        #expect(viewModel.friends.isEmpty)
    }

    @Test func inviteFriendsRequiresGroupAndResetsSaving() async {
        let viewModel = GroupInviteModalViewModel(store: MockGroupInviteStore())
        viewModel.isSaving = true

        let didInvite = await viewModel.inviteFriends(groupId: nil, curUserId: nil)

        #expect(!didInvite)
        #expect(!viewModel.isSaving)
        #expect(viewModel.inviteErrorMessage == "You must select a group to invite members")
    }

    @Test func inviteFriendsWithNoSelectionSucceedsWithoutWriting() async {
        let store = MockGroupInviteStore()
        let viewModel = GroupInviteModalViewModel(store: store)
        viewModel.inviteErrorMessage = "previous error"

        let didInvite = await viewModel.inviteFriends(groupId: "group-1", curUserId: "current-user")

        #expect(didInvite)
        #expect(store.addedMemberships.isEmpty)
        #expect(!viewModel.isSaving)
        #expect(viewModel.inviteErrorMessage == nil)
    }

    @Test func inviteFriendsAddsMembershipsOnlyForSelectedFriends() async {
        let selectedOne = makeUser(id: "friend-1")
        let notSelected = makeUser(id: "friend-2")
        let selectedTwo = makeUser(id: "friend-3")
        let store = MockGroupInviteStore()
        let viewModel = GroupInviteModalViewModel(store: store)
        viewModel.friends = [(selectedOne, true), (notSelected, false), (selectedTwo, true)]

        let didInvite = await viewModel.inviteFriends(groupId: "group-1", curUserId: "current-user")

        #expect(didInvite)
        #expect(store.addedMemberships.map(\.userId) == ["friend-1", "friend-3"])
        #expect(store.addedMemberships.allSatisfy {
            $0.groupId == "group-1" &&
            $0.role == "member" &&
            $0.membershipStatus == "pending" &&
            $0.joinedAt == nil
        })
        #expect(!viewModel.isSaving)
        #expect(viewModel.inviteErrorMessage == nil)
    }

    @Test func inviteFriendsRejectsSelectedFriendWithoutIdAndResetsSaving() async {
        let store = MockGroupInviteStore()
        let viewModel = GroupInviteModalViewModel(store: store)
        viewModel.friends = [(makeUser(id: nil), true)]

        let didInvite = await viewModel.inviteFriends(groupId: "group-1", curUserId: "current-user")

        #expect(!didInvite)
        #expect(store.addedMemberships.isEmpty)
        #expect(!viewModel.isSaving)
        #expect(viewModel.inviteErrorMessage == "You must select a friend to invite them")
    }

    @Test func inviteFriendsSurfacesWriteErrorsAndResetsSaving() async {
        let store = MockGroupInviteStore(addMembershipError: mockError("Invite write failed"))
        let viewModel = GroupInviteModalViewModel(store: store)
        viewModel.friends = [(makeUser(id: "friend-1"), true)]

        let didInvite = await viewModel.inviteFriends(groupId: "group-1", curUserId: "current-user")

        #expect(!didInvite)
        #expect(!viewModel.isSaving)
        #expect(viewModel.inviteErrorMessage == "Invite write failed")
    }

    private func makeUser(id: String?) -> UserProfile {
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
            domain: "GroupInviteModalViewModelTests",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: message]
        )
    }
}

private final class MockGroupInviteStore: GroupInviteStore {
    var friends: [UserProfile]
    var fetchError: Error?
    var addMembershipError: Error?
    private(set) var fetchCall: (userId: String, excluding: [String])?
    private(set) var addedMemberships: [Membership] = []

    init(
        friends: [UserProfile] = [],
        fetchError: Error? = nil,
        addMembershipError: Error? = nil
    ) {
        self.friends = friends
        self.fetchError = fetchError
        self.addMembershipError = addMembershipError
    }

    func fetchFriends(for userId: String, excluding memberIds: [String]) async throws -> [UserProfile] {
        fetchCall = (userId, memberIds)
        if let fetchError {
            throw fetchError
        }
        return friends
    }

    func addMembership(_ membership: Membership) throws {
        if let addMembershipError {
            throw addMembershipError
        }
        addedMemberships.append(membership)
    }
}
