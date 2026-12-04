//
//  RootViewModel.swift
//  Axolotls
//
//  Created by Stephanie Reed on 11/7/26.
//
import Foundation
import Observation

@MainActor
@Observable
final class RootViewModel {
    var pending: [Group] = []
    var isLoading = false
    var errorMessage: String?

    @ObservationIgnored
    private let store: GroupsStore

    init() {
        store = FirestoreGroupsStore()
    }

    init(store: GroupsStore) {
        self.store = store
    }

    func loadPending(for userId: String?) async {
        guard let userId else {
            pending = []
            isLoading = false
            errorMessage = nil
            return
        }
        
        isLoading = true
        errorMessage = nil
        
        do {
            let memberships = try await store.fetchMemberships(userId: userId)

            let pendingGroupIds = Array(Set(memberships
                .filter { $0.membershipStatus == "pending" }
                .map(\.groupId)))
            
            // Find groups matching these memberships
            pending = try await pendingGroupIds.asyncMap { groupId in
                guard let group = try await store.fetchGroup(id: groupId) else {
                    throw RootViewModelError.missingGroup(groupId)
                }
                return group
            }
            
            isLoading = false
        } catch {
            pending = []
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }

    private enum RootViewModelError: LocalizedError {
        case missingGroup(String)
    
        var errorDescription: String? {
            switch self {
            case .missingGroup(let groupId):
                return "The group \(groupId) could not be found."
            }
        }
    }
}
