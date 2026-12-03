import Foundation
import Testing
@testable import Axolotls

struct JoinGroupStoreTests {
    @Test func findGroupIdQueriesJoinCodeAndReturnsFirstDocumentId() async throws {
        var queriedCollection: String?
        var queriedFilters: [FirestoreJoinGroupStore.QueryFilter] = []
        let store = FirestoreJoinGroupStore(
            queryDocumentIDs: { collection, filters in
                queriedCollection = collection
                queriedFilters = filters
                return ["group-1", "group-2"]
            }
        )

        let groupId = try await store.findGroupID(joinCode: "ABC234")

        #expect(groupId == "group-1")
        #expect(queriedCollection == "groups")
        #expect(queriedFilters.count == 1)
        #expect(queriedFilters.first?.field == "join_code")
        #expect(queriedFilters.first?.value == "ABC234")
    }

    @Test func findGroupIdReturnsNilWhenNoGroupMatches() async throws {
        let store = FirestoreJoinGroupStore(queryDocumentIDs: { _, _ in [] })

        let groupId = try await store.findGroupID(joinCode: "ABC234")

        #expect(groupId == nil)
    }

    @Test func membershipExistsQueriesBothUserAndGroupAndReportsMatch() async throws {
        var queriedCollection: String?
        var queriedFilters: [FirestoreJoinGroupStore.QueryFilter] = []
        let store = FirestoreJoinGroupStore(
            queryDocumentIDs: { collection, filters in
                queriedCollection = collection
                queriedFilters = filters
                return ["membership-1"]
            }
        )

        let exists = try await store.membershipExists(userId: "user-1", groupId: "group-1")

        #expect(exists)
        #expect(queriedCollection == "membership")
        #expect(queriedFilters.count == 2)
        #expect(queriedFilters[0].field == "user_id")
        #expect(queriedFilters[0].value == "user-1")
        #expect(queriedFilters[1].field == "group_id")
        #expect(queriedFilters[1].value == "group-1")
    }

    @Test func membershipExistsReportsNoMatch() async throws {
        let store = FirestoreJoinGroupStore(queryDocumentIDs: { _, _ in [] })

        let exists = try await store.membershipExists(userId: "user-1", groupId: "group-1")

        #expect(!exists)
    }

    @Test func membershipExistsPropagatesQueryErrors() async {
        let store = FirestoreJoinGroupStore(queryDocumentIDs: { _, _ in
            throw mockError("Membership query failed")
        })

        do {
            _ = try await store.membershipExists(userId: "user-1", groupId: "group-1")
            Issue.record("Expected membership query to throw")
        } catch {
            #expect(error.localizedDescription == "Membership query failed")
        }
    }

    @Test func addMembershipPassesMembershipToWriter() throws {
        var addedMembership: Membership?
        let store = FirestoreJoinGroupStore(writeMembership: { addedMembership = $0 })
        let membership = Membership(
            userId: "user-1",
            groupId: "group-1",
            role: "member",
            membershipStatus: "active",
            joinedAt: Date(timeIntervalSince1970: 1_000)
        )

        try store.addMembership(membership)

        #expect(addedMembership?.userId == "user-1")
        #expect(addedMembership?.groupId == "group-1")
        #expect(addedMembership?.role == "member")
        #expect(addedMembership?.membershipStatus == "active")
        #expect(addedMembership?.joinedAt == membership.joinedAt)
    }

    @Test func addMembershipPropagatesWriteErrors() {
        let store = FirestoreJoinGroupStore(writeMembership: { _ in
            throw mockError("Membership write failed")
        })

        do {
            try store.addMembership(Membership(
                userId: "user-1",
                groupId: "group-1",
                role: "member",
                membershipStatus: "active",
                joinedAt: nil
            ))
            Issue.record("Expected membership write to throw")
        } catch {
            #expect(error.localizedDescription == "Membership write failed")
        }
    }
}

private func mockError(_ message: String) -> NSError {
    NSError(
        domain: "JoinGroupStoreTests",
        code: 1,
        userInfo: [NSLocalizedDescriptionKey: message]
    )
}
