//
//  ArchiveTests.swift
//  Axolotls
//

import Foundation
import Testing
@testable import Axolotls

@MainActor
struct ArchiveTests {
    private let now = Date(timeIntervalSince1970: 10_000_000)
    private let day: TimeInterval = 24 * 60 * 60

    @Test func groupIsArchivedOnlyAfterThreeDaysPastReveal() {
        #expect(makeGroup(revealAt: now.addingTimeInterval(-3 * day - 60)).isArchived(at: now))
        #expect(!makeGroup(revealAt: now.addingTimeInterval(-3 * day + 60)).isArchived(at: now))
        #expect(!makeGroup(revealAt: now.addingTimeInterval(day)).isArchived(at: now))
    }

    @Test func searchMatchesNameCaseInsensitively() {
        let groups = [makeGroup(id: "1", name: "Beach Trip"), makeGroup(id: "2", name: "Ski Weekend")]

        #expect(Group.filter(groups, matching: "beach").map(\.id) == ["1"])
        #expect(Group.filter(groups, matching: "  ").count == 2)
        #expect(Group.filter(groups, matching: "zzz").isEmpty)
    }

    @Test func groupsSortByMostRecentlyOpened() {
        let groups = [makeGroup(id: "a"), makeGroup(id: "b"), makeGroup(id: "c")]
        let activity = [
            "a": now.addingTimeInterval(-300),
            "b": now,
            "c": now.addingTimeInterval(-100),
        ]

        let sorted = GroupsViewModel.sortedByRecency(groups, lastActivity: activity)

        #expect(sorted.map(\.id) == ["b", "c", "a"])
    }

    @Test func viewModelSplitsCurrentAndArchived() {
        let viewModel = GroupsViewModel()
        viewModel.groups = [
            makeGroup(id: "old", revealAt: Date().addingTimeInterval(-10 * day)),
            makeGroup(id: "recent", revealAt: Date().addingTimeInterval(-1 * day)),
            makeGroup(id: "upcoming", revealAt: Date().addingTimeInterval(day)),
        ]

        #expect(viewModel.archivedGroups.map(\.id) == ["old"])
        #expect(Set(viewModel.currentGroups.compactMap(\.id)) == ["recent", "upcoming"])
    }

    @Test func membershipLastOpenedDefaultsToNil() {
        let membership = Membership(userId: "u", groupId: "g", role: nil, membershipStatus: nil, joinedAt: nil)
        #expect(membership.lastOpenedAt == nil)
    }

    private func makeGroup(id: String = "group-1", name: String = "Axolotls", revealAt: Date? = nil) -> Group {
        Group(
            id: id,
            name: name,
            description: "",
            mode: "party",
            createdAt: Date(timeIntervalSince1970: 1_000),
            revealAt: revealAt ?? now,
            joinCode: "ABC234"
        )
    }
}
