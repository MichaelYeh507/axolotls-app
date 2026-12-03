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
    private(set) var currentDate = Date()

    var upcomingGroups: [Group] {
        groups.filter { $0.revealAt > currentDate }
    }
    
    func loadGroups(for userId: String?) async {
        guard let userId else {
            groups = []
            currentDate = Date()
            isLoading = false
            errorMessage = nil
            return
        }
        
        isLoading = groups.isEmpty // refreshes keep the list on screen instead of flashing a spinner
        errorMessage = nil
        
        do {
            // Find memberships with this user
            let membershipSnapshot = try await Firestore.app
                .collection("membership")
                .whereField("user_id", isEqualTo: userId)
                .getDocuments()

            let memberships = try membershipSnapshot.documents.map {
                try $0.data(as: Membership.self)
            }

            let activeMemberships = memberships.filter { $0.membershipStatus == "active" }
            let lastOpenedByGroupId = Dictionary(grouping: activeMemberships, by: \.groupId)
                .compactMapValues { $0.compactMap(\.lastOpened).max() }
            let activeGroupIds = Array(Set(activeMemberships.map(\.groupId)))
            
            // Find groups matching these memberships
            let groupsWithLastOpened = try await activeGroupIds.asyncMap { groupId -> (group: Group, lastOpened: Date?) in
                let snapshot = try await Firestore.app
                    .collection("groups")
                    .document(groupId)
                    .getDocument()

                guard snapshot.exists else {
                    throw GroupsViewModelError.missingGroup(groupId)
                }

                return (
                    group: try snapshot.data(as: Group.self),
                    lastOpened: lastOpenedByGroupId[groupId]
                )
            }
            groups = groupsWithLastOpened.sorted { lhs, rhs in
                switch (lhs.lastOpened, rhs.lastOpened) {
                case let (lhsDate?, rhsDate?) where lhsDate != rhsDate:
                    return lhsDate > rhsDate
                case (_?, nil):
                    return true
                case (nil, _?):
                    return false
                default:
                    return lhs.group.name.localizedCaseInsensitiveCompare(rhs.group.name) == .orderedAscending
                }
            }.map(\.group)
            currentDate = Date()
            isLoading = false
        } catch {
            groups = []
            currentDate = Date()
            isLoading = false
            errorMessage = error.localizedDescription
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
