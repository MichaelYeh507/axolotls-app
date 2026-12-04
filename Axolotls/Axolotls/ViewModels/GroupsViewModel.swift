//
//  GroupsViewModel.swift
//  Axolotls
//
//  Created by Stephanie Reed on 11/5/26.
//
import Foundation
import Observation

@MainActor
@Observable
final class GroupsViewModel {
    /// Every group the user is an active member of, current and archived.
    var groups: [Group] = []
    var isLoading = false
    var errorMessage: String?
    private(set) var currentDate = Date()

    @ObservationIgnored
    private let store: GroupsStore

    init() {
        store = FirestoreGroupsStore()
    }

    init(store: GroupsStore) {
        self.store = store
    }

    var upcomingGroups: [Group] {
        groups.filter { $0.revealAt > currentDate }
    }

    /// Groups that haven't been archived yet (in last-opened order).
    var currentGroups: [Group] {
        groups.filter { !$0.isArchived(at: currentDate) }
    }

    /// Groups whose event ended more than three days ago, most recently ended first.
    var archivedGroups: [Group] {
        groups.filter { $0.isArchived(at: currentDate) }.sorted { $0.revealAt > $1.revealAt }
    }

    /// Archived groups that ended on this day in an earlier year.
    var onThisDayGroups: [Group] {
        Group.onThisDay(archivedGroups, on: currentDate)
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
            let memberships = try await store.fetchMemberships(userId: userId)

            let activeMemberships = memberships.filter { $0.membershipStatus == "active" }
            let lastOpenedByGroupId = Dictionary(grouping: activeMemberships, by: \.groupId)
                .compactMapValues { $0.compactMap(\.lastOpened).max() }
            let activeGroupIds = Array(Set(activeMemberships.map(\.groupId)))
            
            // Find groups matching these memberships
            let groupsWithLastOpened = try await activeGroupIds.asyncMap { groupId -> (group: Group, lastOpened: Date?) in
                guard let group = try await store.fetchGroup(id: groupId) else {
                    throw GroupsViewModelError.missingGroup(groupId)
                }

                return (
                    group: group,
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
