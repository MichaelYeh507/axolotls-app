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

    @Test func acceptInviteRequiresSignedInUser() async {
        let store = MockFriendsStore()
        let viewModel = InvitesViewModel(store: store)
        viewModel.isSaving = true

        let didAccept = await viewModel.acceptInvite(userId: nil, groupId: "group-1")

        #expect(!didAccept)
        #expect(store.updatedMembership == nil)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == "You must be signed in to accept an invite")
    }

    @Test func acceptInviteRequiresGroup() async {
        let store = MockFriendsStore()
        let viewModel = InvitesViewModel(store: store)
        viewModel.isSaving = true

        let didAccept = await viewModel.acceptInvite(userId: "user-1", groupId: nil)

        #expect(!didAccept)
        #expect(store.updatedMembership == nil)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == "You must select a group to accept it's invite")
    }

    @Test func acceptInviteReportsWhenNoInviteWasFound() async {
        let store = MockFriendsStore()
        let viewModel = InvitesViewModel(store: store)

        let didAccept = await viewModel.acceptInvite(userId: "user-1", groupId: "group-1")

        #expect(!didAccept)
        #expect(store.updatedMembership?.userId == "user-1")
        #expect(store.updatedMembership?.groupId == "group-1")
        #expect(store.updatedMembership?.status == "active")
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == "No invite for this group was found")
    }

    @Test func findInviterLoadsAndStoresTheMatchingUserProfile() async {
        let inviter = makeUser(id: "inviter-1", displayName: "Inviter")
        let store = MockFriendsStore()
        store.membershipRecords = [
            Membership(userId: "current-user", groupId: "group-1", invitedBy: "inviter-1"),
            Membership(userId: "current-user", groupId: "other-group", invitedBy: "other-user"),
            Membership(userId: "other-user", groupId: "group-1", invitedBy: "other-user")
        ]
        store.profiles = [
            "inviter-1": inviter,
            "other-user": makeUser(id: "other-user", displayName: "Other")
        ]
        let viewModel = InvitesViewModel(store: store)

        await viewModel.findInviter(groupId: "group-1", curUserId: "current-user")

        #expect(viewModel.inviter == inviter)
        #expect(store.membershipFetchUserIds == ["current-user"])
        #expect(store.profileFetchIds == ["inviter-1"])
        #expect(!viewModel.isLoading)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func findInviterReportsWhenTheUserProfileIsMissing() async {
        let store = MockFriendsStore()
        store.membershipRecords = [
            Membership(userId: "current-user", groupId: "group-1", invitedBy: "missing-user")
        ]
        let viewModel = InvitesViewModel(store: store)
        viewModel.inviter = makeUser(id: "old-inviter", displayName: "Old")

        await viewModel.findInviter(groupId: "group-1", curUserId: "current-user")

        #expect(viewModel.inviter == nil)
        #expect(store.profileFetchIds == ["missing-user"])
        #expect(!viewModel.isLoading)
        #expect(viewModel.errorMessage == "The inviter's profile could not be found")
    }

    @Test func declineInviteDeletesMembershipThroughStore() async {
        let store = MockFriendsStore()
        store.membershipDeleteResult = true
        let viewModel = InvitesViewModel(store: store)

        let didDecline = await viewModel.declineInvite(userId: "user-1", groupId: "group-1")

        #expect(didDecline)
        #expect(store.deletedMembership?.userId == "user-1")
        #expect(store.deletedMembership?.groupId == "group-1")
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func declineInviteRequiresSignedInUser() async {
        let store = MockFriendsStore()
        let viewModel = InvitesViewModel(store: store)
        viewModel.isSaving = true

        let didDecline = await viewModel.declineInvite(userId: nil, groupId: "group-1")

        #expect(!didDecline)
        #expect(store.deletedMembership == nil)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == "You must be signed in to decline an invite")
    }

    @Test func declineInviteRequiresGroup() async {
        let store = MockFriendsStore()
        let viewModel = InvitesViewModel(store: store)
        viewModel.isSaving = true

        let didDecline = await viewModel.declineInvite(userId: "user-1", groupId: nil)

        #expect(!didDecline)
        #expect(store.deletedMembership == nil)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == "You must select a group to decline it's invite")
    }

    @Test func declineInviteReportsWhenNoInviteWasFound() async {
        let store = MockFriendsStore()
        let viewModel = InvitesViewModel(store: store)

        let didDecline = await viewModel.declineInvite(userId: "user-1", groupId: "group-1")

        #expect(!didDecline)
        #expect(store.deletedMembership?.userId == "user-1")
        #expect(store.deletedMembership?.groupId == "group-1")
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == "No invite for this group was found")
    }

    @Test func declineInviteSurfacesStoreErrors() async {
        let store = MockFriendsStore()
        store.errorToThrow = NSError(
            domain: "FriendsViewModelTests",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: "Firestore unavailable"]
        )
        let viewModel = InvitesViewModel(store: store)

        let didDecline = await viewModel.declineInvite(userId: "user-1", groupId: "group-1")

        #expect(!didDecline)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == "Firestore unavailable")
    }

    @Test func friendsListLoadsProfilesFromMockStore() async {
        let store = MockFriendsStore()
        store.friendRecords = [
            Friend(userId1: "user-1", userId2: "friend-1", status: "accepted"),
            Friend(userId1: "friend-1", userId2: "user-1", status: "accepted"),
            Friend(userId1: "friend-2", userId2: "user-1", status: "accepted"),
            Friend(userId1: "user-1", userId2: "pending-friend", status: "pending")
        ]
        store.profiles = [
            "friend-1": makeUser(id: "friend-1", displayName: "First"),
            "friend-2": makeUser(id: "friend-2", displayName: "Second")
        ]
        let viewModel = FriendsListViewModel(store: store)

        await viewModel.loadFriends(for: "user-1")

        #expect(Set(viewModel.friends.compactMap(\.id)) == Set(["friend-1", "friend-2"]))
        #expect(store.friendFetchCalls.count == 1)
        #expect(store.friendFetchCalls.first?.userId == "user-1")
        #expect(store.friendFetchCalls.first?.status == "accepted")
        #expect(Set(store.profileFetchIds) == Set(["friend-1", "friend-2"]))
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

    @Test func loadFriendsWithoutUserClearsState() async {
        let viewModel = FriendsListViewModel(store: MockFriendsStore())
        viewModel.friends = [makeUser(id: "old-friend", displayName: "Old Friend")]
        viewModel.isLoading = true

        await viewModel.loadFriends(for: nil)

        #expect(viewModel.friends.isEmpty)
        #expect(!viewModel.isLoading)
        #expect(viewModel.errorMessageLoading == "You must be signed in to view friends")
    }

    @Test func loadFriendsReportsStoreErrorsAndSkipsMissingProfiles() async {
        let failedStore = MockFriendsStore()
        failedStore.errorToThrow = mockError("Friends lookup failed")
        let failedViewModel = FriendsListViewModel(store: failedStore)

        await failedViewModel.loadFriends(for: "user-1")

        #expect(failedViewModel.friends.isEmpty)
        #expect(!failedViewModel.isLoading)
        #expect(failedViewModel.errorMessageLoading == "Friends lookup failed")

        // A friend who deleted their account: the rest of the list still loads.
        let missingProfileStore = MockFriendsStore()
        missingProfileStore.friendRecords = [
            Friend(userId1: "user-1", userId2: "missing-user", status: "accepted"),
            Friend(userId1: "kept-user", userId2: "user-1", status: "accepted")
        ]
        missingProfileStore.profiles = ["kept-user": makeUser(id: "kept-user", displayName: "Kept")]
        let missingProfileViewModel = FriendsListViewModel(store: missingProfileStore)

        await missingProfileViewModel.loadFriends(for: "user-1")

        #expect(missingProfileViewModel.friends.map(\.id) == ["kept-user"])
        #expect(!missingProfileViewModel.isLoading)
        #expect(missingProfileViewModel.errorMessageLoading == nil)
    }

    @Test func removeFriendDeletesThroughStore() async {
        let store = MockFriendsStore()
        store.friendshipDeleteResult = true
        let viewModel = FriendsListViewModel(store: store)

        let didRemove = await viewModel.removeFriend(curUserId: "user-1", friendId: "friend-1")

        #expect(didRemove)
        #expect(store.deletedFriendship?.userId == "user-1")
        #expect(store.deletedFriendship?.friendId == "friend-1")
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessageSaving == nil)
    }

    @Test func removeFriendValidatesRequiredIds() async {
        let store = MockFriendsStore()
        let viewModel = FriendsListViewModel(store: store)
        viewModel.isSaving = true

        let withoutUser = await viewModel.removeFriend(curUserId: nil, friendId: "friend-1")
        #expect(!withoutUser)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessageSaving == "You must be signed in to remove a friend")

        viewModel.isSaving = true
        let withoutFriend = await viewModel.removeFriend(curUserId: "user-1", friendId: nil)
        #expect(!withoutFriend)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessageSaving == "You must select a friend to remove them")
        #expect(store.deletedFriendship == nil)
    }

    @Test func removeFriendReportsMissingFriendAndStoreErrors() async {
        let store = MockFriendsStore()
        let viewModel = FriendsListViewModel(store: store)

        let missingFriend = await viewModel.removeFriend(curUserId: "user-1", friendId: "friend-1")
        #expect(!missingFriend)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessageSaving == "This user is not marked as a friend")

        store.errorToThrow = mockError("Friend deletion failed")
        let failedDeletion = await viewModel.removeFriend(curUserId: "user-1", friendId: "friend-1")
        #expect(!failedDeletion)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessageSaving == "Friend deletion failed")
    }

    @Test func loadPendingWithoutUserClearsState() async {
        let viewModel = AddFriendsViewModel(store: MockFriendsStore())
        viewModel.pendingFriends = [makeUser(id: "old-request", displayName: "Old Request")]
        viewModel.isLoadingPending = true

        await viewModel.loadPending(for: nil)

        #expect(viewModel.pendingFriends.isEmpty)
        #expect(!viewModel.isLoadingPending)
        #expect(viewModel.errorMessagePending == "You must be signed in to view friend requests")
    }

    @Test func loadPendingLoadsRequestProfilesFromStore() async {
        let store = MockFriendsStore()
        store.pendingRecords = [
            Friend(userId1: "requester-1", userId2: "user-1", status: "pending"),
            Friend(userId1: "requester-2", userId2: "user-1", status: "pending"),
            Friend(userId1: "ignored", userId2: "user-2", status: "pending"),
            Friend(userId1: "accepted", userId2: "user-1", status: "accepted")
        ]
        store.profiles = [
            "requester-1": makeUser(id: "requester-1", displayName: "First"),
            "requester-2": makeUser(id: "requester-2", displayName: "Second")
        ]
        let viewModel = AddFriendsViewModel(store: store)

        await viewModel.loadPending(for: "user-1")

        #expect(store.pendingRequestUserIds == ["user-1"])
        #expect(Set(store.profileFetchIds) == Set(["requester-1", "requester-2"]))
        #expect(Set(viewModel.pendingFriends.compactMap(\.id)) == Set(["requester-1", "requester-2"]))
        #expect(!viewModel.isLoadingPending)
        #expect(viewModel.errorMessagePending == nil)
    }

    @Test func loadPendingReportsStoreErrorsAndSkipsMissingProfiles() async {
        let failedStore = MockFriendsStore()
        failedStore.errorToThrow = mockError("Request lookup failed")
        let failedViewModel = AddFriendsViewModel(store: failedStore)

        await failedViewModel.loadPending(for: "user-1")

        #expect(failedViewModel.pendingFriends.isEmpty)
        #expect(!failedViewModel.isLoadingPending)
        #expect(failedViewModel.errorMessagePending == "Request lookup failed")

        // A request from someone who deleted their account: the other requests still load.
        let missingProfileStore = MockFriendsStore()
        missingProfileStore.pendingRecords = [
            Friend(userId1: "missing-user", userId2: "user-1", status: "pending"),
            Friend(userId1: "kept-user", userId2: "user-1", status: "pending")
        ]
        missingProfileStore.profiles = ["kept-user": makeUser(id: "kept-user", displayName: "Kept")]
        let missingProfileViewModel = AddFriendsViewModel(store: missingProfileStore)

        await missingProfileViewModel.loadPending(for: "user-1")

        #expect(missingProfileViewModel.pendingFriends.map(\.id) == ["kept-user"])
        #expect(!missingProfileViewModel.isLoadingPending)
        #expect(missingProfileViewModel.errorMessagePending == nil)
    }

    @Test func loadKnownUsersWithoutUserClearsState() async {
        let viewModel = AddFriendsViewModel(store: MockFriendsStore())
        viewModel.knownUsers = [makeUser(id: "old-user", displayName: "Old User")]
        viewModel.isLoadingKnown = true

        await viewModel.loadKnownUsers(for: nil)

        #expect(viewModel.knownUsers.isEmpty)
        #expect(!viewModel.isLoadingKnown)
        #expect(viewModel.errorMessageKnown == "You must be signed in to view suggested users")
    }

    @Test func loadKnownUsersFiltersDeduplicatesSortsAndLimitsCandidates() async {
        let store = MockFriendsStore()
        store.membershipRecords = [
            makeMembership(userId: "user-1", groupId: "group-b", status: "active"),
            makeMembership(userId: "user-1", groupId: "group-a", status: "active"),
            makeMembership(userId: "user-1", groupId: "ignored-group", status: "pending")
        ]
        store.groupMembershipRecords["group-a"] = [
            makeMembership(userId: "candidate-a", groupId: "group-a", status: "active"),
            makeMembership(userId: "candidate-b", groupId: "group-a", status: "active"),
            makeMembership(userId: "candidate-c", groupId: "group-a", status: "active"),
            makeMembership(userId: "candidate-d", groupId: "group-a", status: "active"),
            makeMembership(userId: "friend", groupId: "group-a", status: "active"),
            makeMembership(userId: "inactive", groupId: "group-a", status: "pending")
        ]
        store.groupMembershipRecords["group-b"] = [
            makeMembership(userId: "candidate-b", groupId: "group-b", status: "active"),
            makeMembership(userId: "candidate-e", groupId: "group-b", status: "active"),
            makeMembership(userId: "candidate-f", groupId: "group-b", status: "active"),
            makeMembership(userId: "candidate-g", groupId: "group-b", status: "active")
        ]
        store.friendRecords = [
            Friend(userId1: "friend", userId2: "user-1", status: "pending")
        ]
        store.profiles = [
            "candidate-a": makeUser(id: "candidate-a", displayName: "Zulu"),
            "candidate-b": makeUser(id: "candidate-b", displayName: "Alpha"),
            "candidate-c": makeUser(id: "candidate-c", displayName: "Foxtrot"),
            "candidate-d": makeUser(id: "candidate-d", displayName: "Bravo"),
            "candidate-e": makeUser(id: "candidate-e", displayName: "Echo"),
            "candidate-f": makeUser(id: "candidate-f", displayName: "Charlie"),
            "candidate-g": makeUser(id: "candidate-g", displayName: "Delta")
        ]
        let viewModel = AddFriendsViewModel(store: store)

        await viewModel.loadKnownUsers(for: "user-1")

        #expect(store.membershipFetchUserIds == ["user-1"])
        #expect(store.groupMembershipFetchCalls.map { $0.groupId } == ["group-a", "group-b"])
        #expect(store.groupMembershipFetchCalls.allSatisfy { $0.excludingUserId == "user-1" })
        #expect(store.friendFetchCalls.last?.userId == "user-1")
        #expect(store.friendFetchCalls.last?.status == nil)
        #expect(viewModel.knownUsers.map(\.displayName) == ["Alpha", "Bravo", "Charlie", "Delta", "Echo"])
        #expect(viewModel.knownUsers.count == 5)
        #expect(!viewModel.isLoadingKnown)
        #expect(viewModel.errorMessageKnown == nil)
    }

    @Test func loadKnownUsersReportsStoreErrorsAndSkipsMissingProfiles() async {
        let failedStore = MockFriendsStore()
        failedStore.errorToThrow = mockError("Membership lookup failed")
        let failedViewModel = AddFriendsViewModel(store: failedStore)

        await failedViewModel.loadKnownUsers(for: "user-1")

        #expect(failedViewModel.knownUsers.isEmpty)
        #expect(!failedViewModel.isLoadingKnown)
        #expect(failedViewModel.errorMessageKnown == "Membership lookup failed")

        // A groupmate who deleted their account: the other suggestions still load.
        let missingProfileStore = MockFriendsStore()
        missingProfileStore.membershipRecords = [
            makeMembership(userId: "user-1", groupId: "group-1", status: "active")
        ]
        missingProfileStore.groupMembershipRecords["group-1"] = [
            makeMembership(userId: "missing-user", groupId: "group-1", status: "active"),
            makeMembership(userId: "kept-user", groupId: "group-1", status: "active")
        ]
        missingProfileStore.profiles = ["kept-user": makeUser(id: "kept-user", displayName: "Kept")]
        let missingProfileViewModel = AddFriendsViewModel(store: missingProfileStore)

        await missingProfileViewModel.loadKnownUsers(for: "user-1")

        #expect(missingProfileViewModel.knownUsers.map(\.id) == ["kept-user"])
        #expect(!missingProfileViewModel.isLoadingKnown)
        #expect(missingProfileViewModel.errorMessageKnown == nil)
    }

    @Test func requestFriendValidatesRequiredIds() async {
        let store = MockFriendsStore()
        let viewModel = AddFriendsViewModel(store: store)
        viewModel.isSaving = true

        let withoutCurrentUser = await viewModel.requestFriend(curUserId: nil, requestedUserId: "user-2")
        #expect(!withoutCurrentUser)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessageRequest == "You must be signed in to request a friend")

        viewModel.isSaving = true
        let withoutRequestedUser = await viewModel.requestFriend(curUserId: "user-1", requestedUserId: nil)
        #expect(!withoutRequestedUser)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessageRequest == "You must select a user to request them")
        #expect(store.friendFetchCalls.isEmpty)
    }

    @Test func requestFriendRejectsExistingRelationshipsInEitherDirection() async {
        let relationships = [
            Friend(userId1: "user-1", userId2: "user-2", status: "accepted"),
            Friend(userId1: "user-2", userId2: "user-1", status: "pending")
        ]

        for relationship in relationships {
            let store = MockFriendsStore()
            store.friendRecords = [relationship]
            let viewModel = AddFriendsViewModel(store: store)

            let didRequest = await viewModel.requestFriend(curUserId: "user-1", requestedUserId: "user-2")

            #expect(!didRequest)
            #expect(store.addedFriend == nil)
            #expect(!viewModel.isSaving)
            #expect(viewModel.errorMessageRequest == "You are already friends with this user")
        }
    }

    @Test func requestFriendSurfacesLookupAndWriteErrors() async {
        let lookupFailureStore = MockFriendsStore()
        lookupFailureStore.errorToThrow = mockError("Friend lookup failed")
        let lookupFailureViewModel = AddFriendsViewModel(store: lookupFailureStore)

        let lookupSucceeded = await lookupFailureViewModel.requestFriend(
            curUserId: "user-1",
            requestedUserId: "user-2"
        )

        #expect(!lookupSucceeded)
        #expect(!lookupFailureViewModel.isSaving)
        #expect(lookupFailureViewModel.errorMessageRequest == "Friend lookup failed")

        let writeFailureStore = MockFriendsStore()
        writeFailureStore.addFriendError = mockError("Friend request write failed")
        let writeFailureViewModel = AddFriendsViewModel(store: writeFailureStore)

        let writeSucceeded = await writeFailureViewModel.requestFriend(
            curUserId: "user-1",
            requestedUserId: "user-2"
        )

        #expect(!writeSucceeded)
        #expect(!writeFailureViewModel.isSaving)
        #expect(writeFailureViewModel.errorMessageRequest == "Friend request write failed")
    }

    @Test func acceptRequestValidatesRequiredIds() async {
        let store = MockFriendsStore()
        let viewModel = AddFriendsViewModel(store: store)
        viewModel.isSavingAccept = true

        let withoutCurrentUser = await viewModel.acceptRequest(curUserId: nil, requestUserId: "requester")
        #expect(!withoutCurrentUser)
        #expect(!viewModel.isSavingAccept)
        #expect(viewModel.errorMessageAccept == "You must be signed in to accept a request")

        viewModel.isSavingAccept = true
        let withoutRequester = await viewModel.acceptRequest(curUserId: "user-1", requestUserId: nil)
        #expect(!withoutRequester)
        #expect(!viewModel.isSavingAccept)
        #expect(viewModel.errorMessageAccept == "You must select a user to accept their request")
        #expect(store.updatedFriendRequest == nil)
    }

    @Test func acceptRequestUpdatesCorrectFriendRequest() async {
        let store = MockFriendsStore()
        store.friendRequestUpdateResult = true
        let viewModel = AddFriendsViewModel(store: store)

        let didAccept = await viewModel.acceptRequest(curUserId: "user-1", requestUserId: "requester")

        #expect(didAccept)
        #expect(store.updatedFriendRequest?.userId == "requester")
        #expect(store.updatedFriendRequest?.recipientId == "user-1")
        #expect(store.updatedFriendRequest?.status == "accepted")
        #expect(!viewModel.isSavingAccept)
        #expect(viewModel.errorMessageAccept == nil)
    }

    @Test func acceptRequestReportsMissingRequestAndStoreErrors() async {
        let store = MockFriendsStore()
        let viewModel = AddFriendsViewModel(store: store)

        let missingRequest = await viewModel.acceptRequest(curUserId: "user-1", requestUserId: "requester")
        #expect(!missingRequest)
        #expect(!viewModel.isSavingAccept)
        #expect(viewModel.errorMessageAccept == "No request from this friend was found")

        store.errorToThrow = mockError("Request update failed")
        let failedUpdate = await viewModel.acceptRequest(curUserId: "user-1", requestUserId: "requester")
        #expect(!failedUpdate)
        #expect(!viewModel.isSavingAccept)
        #expect(viewModel.errorMessageAccept == "Request update failed")
    }

    @Test func declineRequestValidatesRequiredIds() async {
        let store = MockFriendsStore()
        let viewModel = AddFriendsViewModel(store: store)
        viewModel.isSavingDecline = true

        let withoutCurrentUser = await viewModel.declineRequest(curUserId: nil, requestUserId: "requester")
        #expect(!withoutCurrentUser)
        #expect(!viewModel.isSavingDecline)
        #expect(viewModel.errorMessageDecline == "You must be signed in to decline a request")

        viewModel.isSavingDecline = true
        let withoutRequester = await viewModel.declineRequest(curUserId: "user-1", requestUserId: nil)
        #expect(!withoutRequester)
        #expect(!viewModel.isSavingDecline)
        #expect(viewModel.errorMessageDecline == "You must select a user to decline their request")
        #expect(store.deletedFriendRequest == nil)
    }

    @Test func declineRequestDeletesCorrectFriendRequest() async {
        let store = MockFriendsStore()
        store.friendRequestDeleteResult = true
        let viewModel = AddFriendsViewModel(store: store)

        let didDecline = await viewModel.declineRequest(curUserId: "user-1", requestUserId: "requester")

        #expect(didDecline)
        #expect(store.deletedFriendRequest?.userId == "requester")
        #expect(store.deletedFriendRequest?.recipientId == "user-1")
        #expect(!viewModel.isSavingDecline)
        #expect(viewModel.errorMessageDecline == nil)
    }

    @Test func declineRequestReportsMissingRequestAndStoreErrors() async {
        let store = MockFriendsStore()
        let viewModel = AddFriendsViewModel(store: store)

        let missingRequest = await viewModel.declineRequest(curUserId: "user-1", requestUserId: "requester")
        #expect(!missingRequest)
        #expect(!viewModel.isSavingDecline)
        #expect(viewModel.errorMessageDecline == "No request from this friend was found")

        store.errorToThrow = mockError("Request deletion failed")
        let failedDeletion = await viewModel.declineRequest(curUserId: "user-1", requestUserId: "requester")
        #expect(!failedDeletion)
        #expect(!viewModel.isSavingDecline)
        #expect(viewModel.errorMessageDecline == "Request deletion failed")
    }

    @Test func requestByUsernameValidatesSignInAndUsername() async {
        let store = MockFriendsStore()
        let viewModel = AddFriendsViewModel(store: store)

        let withoutUser = await viewModel.requestByUser(curUserId: nil, username: "validuser")
        #expect(!withoutUser)
        #expect(viewModel.errorMessageUsernameRequest == "You must be signed in to request a friend")
        #expect(store.usernameClaimFetches.isEmpty)

        let withoutUsername = await viewModel.requestByUser(curUserId: "user-1", username: nil)
        #expect(!withoutUsername)
        #expect(viewModel.errorMessageUsernameRequest == "You must select a username to find a user")

        let invalidUsername = await viewModel.requestByUser(curUserId: "user-1", username: "not valid")
        #expect(!invalidUsername)
        #expect(viewModel.errorMessageUsernameRequest == "Enter a valid username")
        #expect(store.usernameClaimFetches.isEmpty)
    }

    @Test func requestByUsernameRejectsUnknownSelfAndMissingIdProfiles() async {
        let unknownStore = MockFriendsStore()
        let unknownViewModel = AddFriendsViewModel(store: unknownStore)

        let unknownUser = await unknownViewModel.requestByUser(curUserId: "user-1", username: "unknown")
        #expect(!unknownUser)
        #expect(unknownViewModel.errorMessageUsernameRequest == "No user found with username @unknown")

        let selfStore = MockFriendsStore()
        selfStore.usernameClaims["userone"] = UsernameClaim(userId: "user-1")
        selfStore.profiles["user-1"] = makeUser(id: "user-1", displayName: "User One")
        let selfViewModel = AddFriendsViewModel(store: selfStore)

        let selfRequest = await selfViewModel.requestByUser(curUserId: "user-1", username: "userone")
        #expect(!selfRequest)
        #expect(selfViewModel.errorMessageUsernameRequest == "You can't send a friend request to yourself")

        let missingIdStore = MockFriendsStore()
        missingIdStore.usernameClaims["noid"] = UsernameClaim(userId: "missing-id")
        missingIdStore.profiles["missing-id"] = makeUser(id: nil, displayName: "No ID")
        let missingIdViewModel = AddFriendsViewModel(store: missingIdStore)

        let missingIdRequest = await missingIdViewModel.requestByUser(curUserId: "user-1", username: "noid")
        #expect(!missingIdRequest)
        #expect(missingIdViewModel.errorMessageUsernameRequest == "The requested user's profile could not be found")
    }

    @Test func requestByUsernameFindsAndRequestsNormalizedUsername() async {
        let store = MockFriendsStore()
        store.usernameClaims["targetuser"] = UsernameClaim(userId: "target-id")
        store.profiles["target-id"] = makeUser(id: "target-id", displayName: "Target User")
        let viewModel = AddFriendsViewModel(store: store)

        let didRequest = await viewModel.requestByUser(curUserId: "user-1", username: "  TARGETUSER ")

        #expect(didRequest)
        #expect(store.usernameClaimFetches == ["targetuser"])
        #expect(store.addedFriend?.userId1 == "user-1")
        #expect(store.addedFriend?.userId2 == "target-id")
        #expect(store.addedFriend?.status == "pending")
        #expect(viewModel.errorMessageUsernameRequest == nil)
    }

    @Test func requestByUsernamePropagatesFriendRequestFailures() async {
        let store = MockFriendsStore()
        store.usernameClaims["targetuser"] = UsernameClaim(userId: "target-id")
        store.profiles["target-id"] = makeUser(id: "target-id", displayName: "Target User")
        store.friendRecords = [
            Friend(userId1: "target-id", userId2: "user-1", status: "accepted")
        ]
        let viewModel = AddFriendsViewModel(store: store)

        let didRequest = await viewModel.requestByUser(curUserId: "user-1", username: "targetuser")

        #expect(!didRequest)
        #expect(viewModel.errorMessageRequest == "You are already friends with this user")
        #expect(viewModel.errorMessageUsernameRequest == "You are already friends with this user")
        #expect(!viewModel.isSaving)
    }

    @Test func findUserValidatesAndNormalizesUsernames() async {
        let store = MockFriendsStore()
        let viewModel = AddFriendsViewModel(store: store)

        let missingUsername = await viewModel.findUser(for: nil)
        #expect(missingUsername == nil)
        #expect(!viewModel.isLoadingUserSearch)
        #expect(viewModel.errorMessageUserSearch == "You must select a username to find a user")

        let invalidUsername = await viewModel.findUser(for: "invalid username")
        #expect(invalidUsername == nil)
        #expect(!viewModel.isLoadingUserSearch)
        #expect(viewModel.errorMessageUserSearch == "Enter a valid username")
        #expect(store.usernameClaimFetches.isEmpty)

        store.usernameClaims["targetuser"] = UsernameClaim(userId: "target-id")
        let profile = makeUser(id: "target-id", displayName: "Target User")
        store.profiles["target-id"] = profile

        let foundUser = await viewModel.findUser(for: " TARGETUSER ")
        #expect(foundUser?.id == profile.id)
        #expect(store.usernameClaimFetches == ["targetuser"])
        #expect(!viewModel.isLoadingUserSearch)
        #expect(viewModel.errorMessageUserSearch == nil)
    }

    @Test func findUserReportsMissingClaimProfileAndStoreErrors() async {
        let store = MockFriendsStore()
        let viewModel = AddFriendsViewModel(store: store)

        let missingClaim = await viewModel.findUser(for: "unknown")
        #expect(missingClaim == nil)
        #expect(viewModel.errorMessageUserSearch == "No user found with username @unknown")

        store.usernameClaims["missing"] = UsernameClaim(userId: "missing-profile")
        let missingProfile = await viewModel.findUser(for: "missing")
        #expect(missingProfile == nil)
        #expect(viewModel.errorMessageUserSearch == "The user profile missing-profile could not be found.")
        #expect(!viewModel.isLoadingUserSearch)

        store.errorToThrow = mockError("Username lookup failed")
        let failedLookup = await viewModel.findUser(for: "another")
        #expect(failedLookup == nil)
        #expect(viewModel.errorMessageUserSearch == "Username lookup failed")
        #expect(!viewModel.isLoadingUserSearch)
    }

    private func makeUser(id: String?, displayName: String) -> UserProfile {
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

    private func mockError(_ message: String) -> NSError {
        NSError(
            domain: "FriendsViewModelTests",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: message]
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
    var addFriendError: Error?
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
    private(set) var friendFetchCalls: [(userId: String, status: String?)] = []
    private(set) var pendingRequestUserIds: [String] = []
    private(set) var membershipFetchUserIds: [String] = []
    private(set) var groupMembershipFetchCalls: [(groupId: String, excludingUserId: String)] = []
    private(set) var profileFetchIds: [String] = []
    private(set) var usernameClaimFetches: [String] = []

    func friends(forUser userId: String, status: String?) async throws -> [Friend] {
        try throwIfNeeded()
        friendFetchCalls.append((userId, status))
        return friendRecords.filter { friend in
            let involvesUser = friend.userId1 == userId || friend.userId2 == userId
            return involvesUser && (status == nil || friend.status == status)
        }
    }

    func pendingRequests(to userId: String) async throws -> [Friend] {
        try throwIfNeeded()
        pendingRequestUserIds.append(userId)
        return pendingRecords.filter { $0.userId2 == userId && $0.status == "pending" }
    }

    func memberships(forUser userId: String) async throws -> [Membership] {
        try throwIfNeeded()
        membershipFetchUserIds.append(userId)
        return membershipRecords.filter { $0.userId == userId }
    }

    func memberships(inGroup groupId: String, excluding userId: String) async throws -> [Membership] {
        try throwIfNeeded()
        groupMembershipFetchCalls.append((groupId, userId))
        return (groupMembershipRecords[groupId] ?? []).filter { $0.userId != userId }
    }

    func userProfile(id: String) async throws -> UserProfile? {
        try throwIfNeeded()
        profileFetchIds.append(id)
        return profiles[id]
    }

    func usernameClaim(username: String) async throws -> UsernameClaim? {
        try throwIfNeeded()
        usernameClaimFetches.append(username)
        return usernameClaims[username]
    }

    func addFriend(_ friend: Friend) throws {
        try throwIfNeeded()
        if let addFriendError {
            throw addFriendError
        }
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
