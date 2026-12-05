//
//  CoverageGapTests.swift
//  AxolotlsTests
//
//  Edge cases in models and view models that other test files don't reach.
//  No Firebase or Gemini: every store and service is a fake.
//

import Foundation
import Testing
import UIKit
@testable import Axolotls

private struct GapError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

private let base = Date(timeIntervalSince1970: 1_800_000_000)

private func makeGroup(id: String? = "g", name: String = "Trip", mode: String = "party",
                       createdAt: Date = base, revealAt: Date) -> Group {
    Group(id: id, name: name, description: "", mode: mode,
          createdAt: createdAt, revealAt: revealAt, joinCode: "ABC234")
}

@MainActor
private func eventually(_ condition: () -> Bool) async {
    for _ in 0..<300 where !condition() {
        try? await Task.sleep(for: .milliseconds(10))
    }
}

// MARK: - Models

struct ModelEdgeCaseTests {
    @Test func playingGameWithoutAStartTimeIsNotActive() {
        var session = GameSession(groupId: "g", hostId: "amy", createdAt: base)
        session.gameStatus = .playing
        session.startedAt = nil
        #expect(!session.isActive(at: base))
    }

    @Test func timelineWithNoRoundsEndsWhenItStarts() {
        let timeline = GameTimeline(startedAt: base, roundCount: 0)
        #expect(timeline.endsAt == base)
    }

    @Test func repeatingPromptWithoutDocumentIDUsesItsOrder() throws {
        let group = makeGroup(revealAt: base.addingTimeInterval(10 * 60 * 60))
        let unsaved = Quest(id: nil, prompt: "Snap the sunset", checkable: true, order: 3,
                            startsAt: base, endsAt: base.addingTimeInterval(60), source: .gemini)

        let quest = try #require(GroupPrompts.repeatingQuest(from: [unsaved], group: group,
                                                             at: base.addingTimeInterval(5 * 60 * 60)))
        #expect(quest.id == "q_03")
        #expect(quest.prompt == "Snap the sunset")
    }

    @Test func builtInPromptForUnsavedGroupUsesItsName() throws {
        let unsaved = makeGroup(id: nil, name: "Beach Day", revealAt: base.addingTimeInterval(60 * 60))
        let saved = makeGroup(id: "Beach Day", name: "Other", revealAt: base.addingTimeInterval(60 * 60))

        let fromName = try #require(BuiltInQuests.quest(for: unsaved, at: base))
        let fromId = try #require(BuiltInQuests.quest(for: saved, at: base))
        #expect(fromName.prompt == fromId.prompt)    // same key ("Beach Day"), same prompt
    }

    @Test func nextRevealTimeIsTheSoonestFutureReveal() {
        let groups = [
            makeGroup(id: "past", revealAt: base.addingTimeInterval(-60)),
            makeGroup(id: "later", revealAt: base.addingTimeInterval(600)),
            makeGroup(id: "soon", revealAt: base.addingTimeInterval(60)),
        ]
        #expect(GroupReveal.nextRevealTime(in: groups, after: base) == base.addingTimeInterval(60))
        #expect(GroupReveal.nextRevealTime(in: [groups[0]], after: base) == nil)
    }

    @Test func revealStoreThatCannotSaveDoesNotCrash() throws {
        // A plain file where the folder should be, so creating the folder fails.
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let blocker = folder.appending(path: "blocker")
        try Data().write(to: blocker)
        defer { try? FileManager.default.removeItem(at: folder) }

        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let store = FileRevealSeenStore(fileURL: blocker.appending(path: "seen.json"), legacyDefaults: defaults)

        store.markSeen(groupID: "g")

        #expect(!store.hasSeen(groupID: "g"))
    }
}

// MARK: - GroupsViewModel archive lists

private final class GapGroupsStore: GroupsStore {
    let groups: [Group]
    init(_ groups: [Group]) { self.groups = groups }

    func fetchMemberships(userId: String) async throws -> [Membership] {
        groups.map { Membership(userId: userId, groupId: $0.id!, role: "member",
                                membershipStatus: "active", joinedAt: nil) }
    }
    func fetchGroup(id: String) async throws -> Group? {
        groups.first { $0.id == id }
    }
}

@MainActor
struct GroupsViewModelArchiveTests {
    @Test func splitsCurrentArchivedAndOnThisDay() async {
        let now = Date()
        let day: TimeInterval = 24 * 60 * 60
        let lastYear = Calendar.current.date(byAdding: .year, value: -1, to: now)!
        let viewModel = GroupsViewModel(store: GapGroupsStore([
            makeGroup(id: "upcoming", revealAt: now.addingTimeInterval(day)),
            makeGroup(id: "justEnded", revealAt: now.addingTimeInterval(-day)),
            makeGroup(id: "old", revealAt: now.addingTimeInterval(-40 * day)),
            makeGroup(id: "anniversary", revealAt: lastYear),
        ]))

        await viewModel.loadGroups(for: "me")

        #expect(Set(viewModel.currentGroups.compactMap(\.id)) == ["upcoming", "justEnded"])
        #expect(viewModel.archivedGroups.map(\.id) == ["old", "anniversary"])
        #expect(viewModel.onThisDayGroups.map(\.id) == ["anniversary"])
    }
}

// MARK: - GroupRevealViewModel

private final class GapSeenStore: RevealSeenStore {
    var seen: Set<String> = []
    func hasSeen(groupID: String) -> Bool { seen.contains(groupID) }
    func markSeen(groupID: String) { seen.insert(groupID) }
}

private final class GapClock {
    var date: Date
    init(_ date: Date) { self.date = date }
}

@MainActor
struct GroupRevealWatchTests {
    @Test func popupAppearsWhenAGroupEndsWhileWatching() async {
        let clock = GapClock(base)
        var sleeps: [TimeInterval] = []
        let viewModel = GroupRevealViewModel(store: GapSeenStore(), now: { clock.date }, sleep: { seconds in
            sleeps.append(seconds)
            clock.date = clock.date.addingTimeInterval(seconds)   // time passes instantly
        })
        let group = makeGroup(revealAt: base.addingTimeInterval(60))

        await viewModel.watch([group])     // sleeps until the end, shows the popup, nothing left to wait for

        #expect(viewModel.readyGroup?.id == "g")
        #expect(sleeps == [60.5])          // waited until the reveal, plus half a second
    }

    @Test func noUpcomingRevealsMeansNoWaiting() async {
        var slept = false
        let viewModel = GroupRevealViewModel(store: GapSeenStore(), now: { base }, sleep: { _ in slept = true })

        await viewModel.watch([makeGroup(revealAt: base.addingTimeInterval(-60))])

        #expect(viewModel.readyGroup?.id == "g")   // already over, so it shows straight away
        #expect(!slept)
    }

    @Test func realSleepStopsRightAwayWhenCancelled() async {
        // The app's default sleep. Cancelled before it starts, so it returns at once.
        let viewModel = GroupRevealViewModel(store: GapSeenStore(), now: { base })
        let watching = Task { await viewModel.watch([makeGroup(revealAt: base.addingTimeInterval(3600))]) }
        watching.cancel()
        await watching.value
        #expect(viewModel.readyGroup == nil)
    }

    @Test func leavingStopsWatching() async {
        let viewModel = GroupRevealViewModel(store: GapSeenStore(), now: { base }, sleep: { _ in
            throw CancellationError()           // what Task.sleep does when the view goes away
        })

        await viewModel.watch([makeGroup(revealAt: base.addingTimeInterval(3600))])

        #expect(viewModel.readyGroup == nil)
    }
}

// MARK: - GroupGalleryViewModel

private struct GapPhotoReader: GroupPhotoReading {
    enum Behavior { case normal, cancelAfterLoading, cancelThenFail }
    var behavior: Behavior = .normal

    func photos(inGroup groupId: String) async throws -> [GroupPhoto] {
        switch behavior {
        case .normal:
            return []
        case .cancelAfterLoading:
            withUnsafeCurrentTask { $0?.cancel() }
            return [GroupPhoto(id: "p0", photoAsset: "p0.jpg", groupId: "g", photographerId: "amy", capturedAt: base)]
        case .cancelThenFail:
            withUnsafeCurrentTask { $0?.cancel() }
            throw GapError(message: "Too late")
        }
    }

    func imageData(for photo: GroupPhoto, maxSize: Int64) async throws -> Data {
        guard photo.id == "p0" else { throw GapError(message: "Download failed") }
        return UIGraphicsImageRenderer(size: CGSize(width: 2, height: 2)).pngData { context in
            UIColor.blue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
        }
    }
}

@MainActor
struct GroupGalleryGapTests {
    private func photo(_ id: String) -> GroupPhoto {
        GroupPhoto(id: id, photoAsset: "\(id).jpg", groupId: "g", photographerId: "amy", capturedAt: base)
    }
    
    @Test func usesTheRealClockByDefault() {
        let ended = GroupGalleryViewModel(group: makeGroup(revealAt: Date().addingTimeInterval(-60)),
                                          photoService: GapPhotoReader())
        let upcoming = GroupGalleryViewModel(group: makeGroup(revealAt: Date().addingTimeInterval(3600)),
                                             photoService: GapPhotoReader())
        #expect(ended.isRevealed)
        #expect(!upcoming.isRevealed)
    }
    
    @Test func fullImageDownloadsTheFullPhoto() async {
        let viewModel = GroupGalleryViewModel(group: makeGroup(revealAt: base), photoService: GapPhotoReader(),
                                              now: { base })
        #expect(await viewModel.fullImage(for: photo("p0")) != nil)
        #expect(await viewModel.fullImage(for: photo("p1")) == nil)
    }
    
    @Test func loadReplacedByANewerOneKeepsOldResults() async {
        let viewModel = GroupGalleryViewModel(group: makeGroup(revealAt: base),
                                              photoService: GapPhotoReader(behavior: .cancelAfterLoading),
                                              now: { base })
        await Task { await viewModel.load() }.value
        #expect(viewModel.photos.isEmpty)
        #expect(viewModel.errorMessage == nil)
    }
    
    @Test func errorAfterLeavingIsIgnored() async {
        let viewModel = GroupGalleryViewModel(group: makeGroup(revealAt: base),
                                              photoService: GapPhotoReader(behavior: .cancelThenFail),
                                              now: { base })
        await Task { await viewModel.load() }.value
        #expect(viewModel.errorMessage == nil)
    }
    
    @Test func leavingStopsWaitingForTheReveal() async {
        let viewModel = GroupGalleryViewModel(group: makeGroup(revealAt: base.addingTimeInterval(3600)),
                                              photoService: GapPhotoReader(), now: { base })
        let waiting = Task { await viewModel.waitForReveal() }
        waiting.cancel()               // cancelled before it sleeps, so it returns at once
        await waiting.value
        #expect(!viewModel.isRevealed)
    }
}

// MARK: - EditGroupViewModel

private final class GapEditStore: EditGroupStore {
    var saved: [Group] = []
    var error: Error?
    func saveGroup(_ group: Group) throws {
        if let error { throw error }
        saved.append(group)
    }
}

@MainActor
struct EditGroupStoreGapTests {
    @Test func savesThroughTheGivenStore() async {
        let store = GapEditStore()
        let viewModel = EditGroupViewModel(group: makeGroup(revealAt: base), store: store)
        viewModel.name = "  New name  "
        
        let updated = await viewModel.saveChanges()
        
        #expect(updated?.name == "New name")
        #expect(store.saved.map(\.name) == ["New name"])
    }
    
    @Test func storeErrorIsShown() async {
        let store = GapEditStore()
        store.error = GapError(message: "Save failed")
        let viewModel = EditGroupViewModel(group: makeGroup(revealAt: base), store: store)
        
        #expect(await viewModel.saveChanges() == nil)
        #expect(viewModel.errorMessage == "Save failed")
    }
}

// MARK: - AddFriendsViewModel

/// Returns a friendship that doesn't involve the user, which loadKnownUsers must ignore.
private final class GapFriendsStore: FriendsStore {
    func friends(forUser userId: String, status: String?) async throws -> [Friend] {
        [Friend(userId1: "x", userId2: "y", status: "accepted")]
    }
    func pendingRequests(to userId: String) async throws -> [Friend] { [] }
    func memberships(forUser userId: String) async throws -> [Membership] {
        [Membership(userId: userId, groupId: "g", role: "member", membershipStatus: "active", joinedAt: nil)]
    }
    func memberships(inGroup groupId: String, excluding userId: String) async throws -> [Membership] {
        [Membership(userId: "x", groupId: "g", role: "member", membershipStatus: "active", joinedAt: nil)]
    }
    func userProfile(id: String) async throws -> UserProfile? {
        UserProfile(id: id, username: id, displayName: id.uppercased(), createdAt: base,
                    notificationPreferences: .default)
    }
    func usernameClaim(username: String) async throws -> UsernameClaim? { nil }
    func addFriend(_ friend: Friend) throws {}
    func updateFriendRequest(from userId: String, to recipientId: String, status: String) async throws -> Bool { false }
    func deleteFriendRequest(from userId: String, to recipientId: String) async throws -> Bool { false }
    func deleteFriendship(between userId: String, and friendId: String) async throws -> Bool { false }
    func updateMembership(userId: String, groupId: String, status: String) async throws -> Bool { false }
    func deleteMembership(userId: String, groupId: String) async throws -> Bool { false }
}

@MainActor
struct AddFriendsGapTests {
    @Test func unrelatedFriendshipsDontHideSuggestions() async {
        let viewModel = AddFriendsViewModel(store: GapFriendsStore())
        await viewModel.loadKnownUsers(for: "me")
        // "x" is in the friendship x–y, but that isn't the user's friendship, so x is still suggested.
        #expect(viewModel.knownUsers.map(\.id) == ["x"])
    }
}
