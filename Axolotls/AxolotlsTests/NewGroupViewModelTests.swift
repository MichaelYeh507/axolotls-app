import Foundation
import Testing
@testable import Axolotls

@MainActor
struct NewGroupViewModelTests {
    @Test func createGroupRequiresSignedInUserWithoutCallingStore() async {
        let store = MockNewGroupStore()
        let viewModel = NewGroupViewModel(store: store, joinCodeGenerator: { _ in "ABC234" })
        viewModel.isSaving = true
        viewModel.errorMessage = "previous error"

        let didCreate = await viewModel.createGroup(for: nil)

        #expect(!didCreate)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == "You must be signed in to create a group.")
        #expect(store.joinCodeChecks.isEmpty)
        #expect(store.createdGroups.isEmpty)
        #expect(store.createdMemberships.isEmpty)
    }

    @Test func createGroupStoresTrimmedGroupAndOwnerMembership() async {
        let store = MockNewGroupStore()
        let revealAt = Date(timeIntervalSince1970: 2_000)
        let viewModel = NewGroupViewModel(store: store, joinCodeGenerator: { _ in "ABC234" })
        viewModel.name = "  Weekend Axolotls  "
        viewModel.description = "  Bring snacks  "
        viewModel.mode = "party"
        viewModel.revealAt = revealAt
        viewModel.errorMessage = "previous error"

        let createdAtStart = Date()
        let didCreate = await viewModel.createGroup(for: "owner-1")
        let createdAtEnd = Date()

        #expect(didCreate)
        #expect(store.joinCodeChecks == ["ABC234"])
        #expect(store.createdGroups.count == 1)
        #expect(store.createdGroups[0].name == "Weekend Axolotls")
        #expect(store.createdGroups[0].description == "Bring snacks")
        #expect(store.createdGroups[0].mode == "party")
        #expect(store.createdGroups[0].createdAt >= createdAtStart)
        #expect(store.createdGroups[0].createdAt <= createdAtEnd)
        #expect(store.createdGroups[0].revealAt == revealAt)
        #expect(store.createdGroups[0].joinCode == "ABC234")
        #expect(store.createdGroups[0].id == nil)
        #expect(store.createdMemberships.count == 1)
        #expect(store.createdMemberships[0].userId == "owner-1")
        #expect(store.createdMemberships[0].groupId == "created-group-id")
        #expect(store.createdMemberships[0].role == "owner")
        #expect(store.createdMemberships[0].membershipStatus == "active")
        #expect(store.createdMemberships[0].joinedAt != nil)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == nil)
    }

    @Test func createGroupSurfacesJoinCodeLookupErrors() async {
        let store = MockNewGroupStore(joinCodeError: mockError("Join-code lookup failed"))
        let viewModel = NewGroupViewModel(store: store, joinCodeGenerator: { _ in "ABC234" })

        let didCreate = await viewModel.createGroup(for: "owner-1")

        #expect(!didCreate)
        #expect(store.createdGroups.isEmpty)
        #expect(store.createdMemberships.isEmpty)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == "Join-code lookup failed")
    }

    @Test func createGroupSurfacesGroupWriteErrors() async {
        let store = MockNewGroupStore(createGroupError: mockError("Group write failed"))
        let viewModel = NewGroupViewModel(store: store, joinCodeGenerator: { _ in "ABC234" })

        let didCreate = await viewModel.createGroup(for: "owner-1")

        #expect(!didCreate)
        #expect(store.createdGroups.isEmpty)
        #expect(store.createdMemberships.isEmpty)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == "Group write failed")
    }

    @Test func createGroupSurfacesMembershipWriteErrorsAfterCreatingGroup() async {
        let store = MockNewGroupStore(createMembershipError: mockError("Membership write failed"))
        let viewModel = NewGroupViewModel(store: store, joinCodeGenerator: { _ in "ABC234" })

        let didCreate = await viewModel.createGroup(for: "owner-1")

        #expect(!didCreate)
        #expect(store.createdGroups.count == 1)
        #expect(store.createdMemberships.isEmpty)
        #expect(!viewModel.isSaving)
        #expect(viewModel.errorMessage == "Membership write failed")
    }

    @Test func generateUniqueJoinCodeReturnsFirstUnusedCode() async throws {
        let store = MockNewGroupStore()
        let codes = CodeSequence(["ABC234"])
        let viewModel = NewGroupViewModel(store: store, joinCodeGenerator: { _ in codes.next() })

        let code = try await viewModel.generateUniqueJoinCode()

        #expect(code == "ABC234")
        #expect(store.joinCodeChecks == ["ABC234"])
        #expect(codes.generatedCount == 1)
    }

    @Test func generateUniqueJoinCodeRetriesCodesAlreadyInUse() async throws {
        let store = MockNewGroupStore(existingJoinCodes: ["ABC234", "DEF567"])
        let codes = CodeSequence(["ABC234", "DEF567", "GHJ789"])
        let viewModel = NewGroupViewModel(store: store, joinCodeGenerator: { _ in codes.next() })

        let code = try await viewModel.generateUniqueJoinCode()

        #expect(code == "GHJ789")
        #expect(store.joinCodeChecks == ["ABC234", "DEF567", "GHJ789"])
        #expect(codes.generatedCount == 3)
    }

    @Test func generateUniqueJoinCodeStopsAfterTenCollisions() async throws {
        let store = MockNewGroupStore(existingJoinCodes: ["ABC234"])
        let codes = CodeSequence(Array(repeating: "ABC234", count: 10))
        let viewModel = NewGroupViewModel(store: store, joinCodeGenerator: { _ in codes.next() })

        do {
            _ = try await viewModel.generateUniqueJoinCode()
            Issue.record("Expected join-code generation to fail after ten collisions")
        } catch {
            #expect(error.localizedDescription == "Failed to generate a unique code. Please try again.")
        }

        #expect(store.joinCodeChecks.count == 10)
        #expect(codes.generatedCount == 10)
    }

    @Test func generateUniqueJoinCodePropagatesLookupErrors() async {
        let store = MockNewGroupStore(joinCodeError: mockError("Join-code lookup failed"))
        let viewModel = NewGroupViewModel(store: store, joinCodeGenerator: { _ in "ABC234" })

        do {
            _ = try await viewModel.generateUniqueJoinCode()
            Issue.record("Expected join-code lookup to throw")
        } catch {
            #expect(error.localizedDescription == "Join-code lookup failed")
        }

        #expect(store.joinCodeChecks == ["ABC234"])
    }

    @Test func generateJoinCodeUsesRequestedLengthAndAllowedCharacters() {
        let viewModel = NewGroupViewModel(store: MockNewGroupStore())
        let allowedCharacters = Set("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")

        let code = viewModel.generateJoinCode(length: 32)

        #expect(code.count == 32)
        #expect(code.allSatisfy { allowedCharacters.contains($0) })
    }

    private func mockError(_ message: String) -> NSError {
        NSError(
            domain: "NewGroupViewModelTests",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: message]
        )
    }
}

private final class CodeSequence {
    private let values: [String]
    private(set) var generatedCount = 0

    init(_ values: [String]) {
        self.values = values
    }

    func next() -> String {
        defer { generatedCount += 1 }
        return values[generatedCount]
    }
}

private final class MockNewGroupStore: NewGroupStore {
    private let existingJoinCodes: Set<String>
    private let joinCodeError: Error?
    private let createGroupError: Error?
    private let createMembershipError: Error?
    private(set) var joinCodeChecks: [String] = []
    private(set) var createdGroups: [Group] = []
    private(set) var createdMemberships: [Membership] = []

    init(
        existingJoinCodes: Set<String> = [],
        joinCodeError: Error? = nil,
        createGroupError: Error? = nil,
        createMembershipError: Error? = nil
    ) {
        self.existingJoinCodes = existingJoinCodes
        self.joinCodeError = joinCodeError
        self.createGroupError = createGroupError
        self.createMembershipError = createMembershipError
    }

    func joinCodeExists(_ code: String) async throws -> Bool {
        joinCodeChecks.append(code)
        if let joinCodeError {
            throw joinCodeError
        }
        return existingJoinCodes.contains(code)
    }

    func createGroup(_ group: Group) throws -> String {
        if let createGroupError {
            throw createGroupError
        }
        createdGroups.append(group)
        return "created-group-id"
    }

    func createMembership(_ membership: Membership) throws {
        if let createMembershipError {
            throw createMembershipError
        }
        createdMemberships.append(membership)
    }
}
