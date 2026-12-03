//
//  GroupsViewModel.swift
//  Axolotls
//
//  Created by Stephanie Reed on 11/5/26.
//
import Foundation
import Observation
import FirebaseFirestore

@MainActor
@Observable
final class GroupsViewModel {
    /// Every group the user is an active member of, current and archived.
    var groups: [Group] = []
    /// Group ID -> when the user last opened it (falls back to when they joined).
    var lastActivity: [String: Date] = [:]
    var isLoading = false
    var errorMessage: String?

    /// Groups that haven't been archived yet, most recently opened first.
    var currentGroups: [Group] {
        Self.sortedByRecency(groups.filter { !$0.isArchived() }, lastActivity: lastActivity)
    }

    /// Groups whose event ended more than three days ago, most recently ended first.
    var archivedGroups: [Group] {
        groups.filter { $0.isArchived() }.sorted { $0.revealAt > $1.revealAt }
    }

    /// Archived groups that ended on this day in an earlier year.
    var onThisDayGroups: [Group] {
        Group.onThisDay(archivedGroups)
    }

    static func sortedByRecency(_ groups: [Group], lastActivity: [String: Date]) -> [Group] {
        groups.sorted { a, b in
            let aDate = a.id.flatMap { lastActivity[$0] } ?? a.createdAt
            let bDate = b.id.flatMap { lastActivity[$0] } ?? b.createdAt
            return aDate > bDate
        }
    }
    
    func loadGroups(for userId: String?) async {
        guard let userId else {
            groups = []
            lastActivity = [:]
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
            let activeGroupIds = Array(Set(activeMemberships.map(\.groupId)))

            var activity: [String: Date] = [:]
            for membership in activeMemberships {
                if let date = membership.lastOpenedAt ?? membership.joinedAt {
                    activity[membership.groupId] = max(activity[membership.groupId] ?? date, date)
                }
            }
            
            // Find groups matching these memberships
            groups = try await activeGroupIds.asyncMap { groupId in
                let snapshot = try await Firestore.app
                    .collection("groups")
                    .document(groupId)
                    .getDocument()

                guard snapshot.exists else {
                    throw GroupsViewModelError.missingGroup(groupId)
                }

                return try snapshot.data(as: Group.self)
            }
            lastActivity = activity
            isLoading = false
        } catch {
            groups = []
            lastActivity = [:]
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
