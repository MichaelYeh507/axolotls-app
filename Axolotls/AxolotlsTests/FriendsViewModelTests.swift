import Foundation
import Testing
@testable import Axolotls

@MainActor
struct FriendsViewModelTests {
    @Test func acceptInviteUpdatesMembershipThroughStore() async {
        let store = MockFriendsStore()
        store.membershipUpdateResult = true
        let viewModel = InvitesViewModel(store: store)

        let didAccept = await viewModel.acceptInvite(userId: "user-1", groupId: "group-1")

        #expect(didAccept)
        #expect(store.updatedMembership?.userId == "user-1")
        #expect(store.updatedMembership?.groupId == "group-1")
        #expect(store.updatedMembership?.status == "active")
        #expect(viewModel.isSaving == false)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func acceptInviteSurfacesStoreErrors() async {
        let store = MockFriendsStore()
        store.errorToThrow = NSError(
            domain: "FriendsViewModelTests",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: "Firestore unavailable"]
        )
        let viewModel = InvitesViewModel(store: store)

        let didAccept = await viewModel.acceptInvite(userId: "user-1", groupId: "group-1")

        #expect(didAccept == false)
        #expect(viewModel.isSaving == false)
        #expect(viewModel.errorMessage == "Firestore unavailable")
    }

    @Test func friendsListLoadsProfilesFromMockStore() async {
        let store = MockFriendsStore()
        store.friendRecords = [
            Friend(userId1: "user-1", userId2: "friend-1", status: "accepted"),
            Friend(userId1: "friend-2", userId2: "user-1", status: "accepted")
        ]
        store.profiles = [
            "friend-1": makeUser(id: "friend-1", displayName: "First"),
            "friend-2": makeUser(id: "friend-2", displayName: "Second")
        ]
        let viewModel = FriendsListViewModel(store: store)

        await viewModel.loadFriends(for: "user-1")

        #expect(Set(viewModel.friends.compactMap(\.id)) == Set(["friend-1", "friend-2"]))
        #expect(viewModel.isLoading == false)
        #expect(viewModel.errorMessageLoading == nil)
    }

    @Test func knownUsersExcludesFriendsAndSortsProfiles() async {
        let store = MockFriendsStore()
        store.membershipRecords = [
            makeMembership(userId: "user-1", groupId: "group-1", status: "active")
        ]
        store.groupMembershipRecords["group-1"] = [
            makeMembership(userId: "zulu", groupId: "group-1", status: "active"),
            makeMembership(userId: "already-friend", groupId: "group-1", status: "active"),
            makeMembership(userId: "alpha", groupId: "group-1", status: "active"),
            makeMembership(userId: "inactive", groupId: "group-1", status: "pending")
        ]
        store.friendRecords = [
            Friend(userId1: "user-1", userId2: "already-friend", status: "accepted")
        ]
        store.profiles = [
            "zulu": makeUser(id: "zulu", displayName: "Zulu"),
            "alpha": makeUser(id: "alpha", displayName: "Alpha"),
            "already-friend": makeUser(id: "already-friend", displayName: "Friend"),
            "inactive": makeUser(id: "inactive", displayName: "Inactive")
        ]
        let viewModel = AddFriendsViewModel(store: store)

        await viewModel.loadKnownUsers(for: "user-1")

        #expect(viewModel.knownUsers.compactMap(\.id) == ["alpha", "zulu"])
        #expect(viewModel.isLoadingKnown == false)
        #expect(viewModel.errorMessageKnown == nil)
    }

    @Test func requestFriendAddsPendingFriendThroughStore() async {
        let store = MockFriendsStore()
        let viewModel = AddFriendsViewModel(store: store)

        let didRequest = await viewModel.requestFriend(curUserId: "user-1", requestedUserId: "user-2")

        #expect(didRequest)
        #expect(store.addedFriend?.userId1 == "user-1")
        #expect(store.addedFriend?.userId2 == "user-2")
        #expect(store.addedFriend?.status == "pending")
        #expect(viewModel.isSaving == false)
    }

    private func makeUser(id: String, displayName: String) -> UserProfile {
        UserProfile(
            id: id,
            username: displayName.lowercased(),
            displayName: displayName,
            createdAt: Date(timeIntervalSince1970: 1_000),
            notificationPreferences: .default
        )
    }

    private func makeMembership(userId: String, groupId: String, status: String) -> Membership {
        Membership(
            userId: userId,
            groupId: groupId,
            role: "member",
            membershipStatus: status,
            joinedAt: nil
        )
    }
}

private final class MockFriendsStore: FriendsStore {
    var friendRecords: [Friend] = []
    var pendingRecords: [Friend] = []
    var membershipRecords: [Membership] = []
    var groupMembershipRecords: [String: [Membership]] = [:]
    var profiles: [String: UserProfile] = [:]
    var usernameClaims: [String: UsernameClaim] = [:]
    var errorToThrow: Error?
    var membershipUpdateResult = false
    var membershipDeleteResult = false
    var friendRequestUpdateResult = false
    var friendRequestDeleteResult = false
    var friendshipDeleteResult = false

    private(set) var updatedMembership: (userId: String, groupId: String, status: String)?
    private(set) var deletedMembership: (userId: String, groupId: String)?
    private(set) var updatedFriendRequest: (userId: String, recipientId: String, status: String)?
    private(set) var deletedFriendRequest: (userId: String, recipientId: String)?
    private(set) var deletedFriendship: (userId: String, friendId: String)?
    private(set) var addedFriend: Friend?

    func friends(forUser userId: String, status: String?) async throws -> [Friend] {
        try throwIfNeeded()
        return friendRecords.filter { friend in
            let involvesUser = friend.userId1 == userId || friend.userId2 == userId
            return involvesUser && (status == nil || friend.status == status)
        }
    }

    func pendingRequests(to userId: String) async throws -> [Friend] {
        try throwIfNeeded()
        return pendingRecords.filter { $0.userId2 == userId && $0.status == "pending" }
    }

    func memberships(forUser userId: String) async throws -> [Membership] {
        try throwIfNeeded()
        return membershipRecords.filter { $0.userId == userId }
    }

    func memberships(inGroup groupId: String, excluding userId: String) async throws -> [Membership] {
        try throwIfNeeded()
        return (groupMembershipRecords[groupId] ?? []).filter { $0.userId != userId }
    }

    func userProfile(id: String) async throws -> UserProfile? {
        try throwIfNeeded()
        return profiles[id]
    }

    func usernameClaim(username: String) async throws -> UsernameClaim? {
        try throwIfNeeded()
        return usernameClaims[username]
    }

    func addFriend(_ friend: Friend) throws {
        try throwIfNeeded()
        addedFriend = friend
    }

    func updateFriendRequest(from userId: String, to recipientId: String, status: String) async throws -> Bool {
        try throwIfNeeded()
        updatedFriendRequest = (userId, recipientId, status)
        return friendRequestUpdateResult
    }

    func deleteFriendRequest(from userId: String, to recipientId: String) async throws -> Bool {
        try throwIfNeeded()
        deletedFriendRequest = (userId, recipientId)
        return friendRequestDeleteResult
    }

    func deleteFriendship(between userId: String, and friendId: String) async throws -> Bool {
        try throwIfNeeded()
        deletedFriendship = (userId, friendId)
        return friendshipDeleteResult
    }

    func updateMembership(userId: String, groupId: String, status: String) async throws -> Bool {
        try throwIfNeeded()
        updatedMembership = (userId, groupId, status)
        return membershipUpdateResult
    }

    func deleteMembership(userId: String, groupId: String) async throws -> Bool {
        try throwIfNeeded()
        deletedMembership = (userId, groupId)
        return membershipDeleteResult
    }

    private func throwIfNeeded() throws {
        if let errorToThrow {
            throw errorToThrow
        }
    }
}
