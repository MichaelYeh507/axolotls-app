//
//  GroupsViewModel.swift
//  Axolotls
//
//  Created by Stephanie Reed on 11/5/26.
//
import Observation
import FirebaseFirestore

@MainActor
@Observable
final class GroupsViewModel {
    var groups: [Group] = []
    var isLoading = false
    var errorMessage: String?

    @ObservationIgnored
    private let fetchGroups: (String) async throws -> [Group]

    init() {
        fetchGroups = { userId in
            try await Self.fetchGroups(for: userId)
        }
    }

    init(fetchGroups: @escaping (String) async throws -> [Group]) {
        self.fetchGroups = fetchGroups
    }
    
    func loadGroups(for userId: String?) async {
        guard let userId else {
            groups = []
            isLoading = false
            errorMessage = nil
            return
        }
        
        isLoading = groups.isEmpty // refreshes keep the list on screen instead of flashing a spinner
        errorMessage = nil
        
        do {
            groups = try await fetchGroups(userId)
            isLoading = false
        } catch {
            groups = []
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }

    private static func fetchGroups(for userId: String) async throws -> [Group] {
        let membershipSnapshot = try await Firestore.app
            .collection("membership")
            .whereField("user_id", isEqualTo: userId)
            .getDocuments()

        let memberships = try membershipSnapshot.documents.map {
            try $0.data(as: Membership.self)
        }

        let activeGroupIds = Array(Set(memberships
            .filter { $0.membershipStatus == "active" }
            .map(\.groupId)))

        return try await activeGroupIds.asyncMap { groupId in
            let snapshot = try await Firestore.app
                .collection("groups")
                .document(groupId)
                .getDocument()

            guard snapshot.exists else {
                throw GroupsViewModelError.missingGroup(groupId)
            }

            return try snapshot.data(as: Group.self)
        }
    }
    
    private enum GroupsViewModelError: LocalizedError {
        case missingGroup(String)
    
        var errorDescription: String? {
            switch self {
            case .missingGroup(let groupId):
                return "The group \(groupId) could not be found."
            }
        }
    }
    
}

extension Array {
    func asyncMap<T>(
        _ transform: (Element) async throws -> T
    ) async throws -> [T] {
        var result: [T] = []
        result.reserveCapacity(count)
        
        for element in self {
            result.append(try await transform(element))
        }
        
        return result
    }
}
