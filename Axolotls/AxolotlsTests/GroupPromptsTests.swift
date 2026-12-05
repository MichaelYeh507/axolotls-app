//
//  GroupPromptsTests.swift
//  AxolotlsTests
//
//  Part C (Photos), Version 2: Gemini photo prompts. No network: Gemini and
//  Firestore are replaced by fakes, so these run on the Simulator with ⌘U.
//

import Foundation
import Testing
@testable import Axolotls

// MARK: - Fixtures

private let start = Date(timeIntervalSince1970: 1_800_000_000)
private let hour: TimeInterval = 60 * 60

/// Tartan Formal: created at `start`, ends `hours` later.
private func makeEvent(id: String? = "g_tartan", mode: String = "party", hours: Double = 5) -> Group {
    Group(id: id, name: "Tartan Formal", description: "Friday night at the Union",
          mode: mode, createdAt: start, revealAt: start.addingTimeInterval(hours * hour), joinCode: "K7P2QX")
}

private func idea(_ prompt: String, checkable: Bool = false) -> QuestIdea {
    QuestIdea(prompt: prompt, checkable: checkable)
}

private let threeIdeas = [
    idea("Snap the best dance move"),
    idea("Take a photo of someone in tartan", checkable: true),
    idea("Capture the group on the Union steps"),
]

private struct FakeError: LocalizedError {
    var errorDescription: String? { "Gemini is down." }
}

@MainActor
private final class FakePromptWriter: PromptIdeaWriting {
    struct Request {
        let name: String
        let description: String
        let mode: String
        let count: Int
    }

    var ideas: [QuestIdea]
    var error: Error?
    var delay: Duration?
    private(set) var requests: [Request] = []

    init(_ ideas: [QuestIdea] = threeIdeas) { self.ideas = ideas }

    func promptIdeas(name: String, description: String, mode: String, count: Int) async throws -> [QuestIdea] {
        requests.append(Request(name: name, description: description, mode: mode, count: count))
        if let delay { try await Task.sleep(for: delay) }
        if let error { throw error }
        return ideas
    }
}

@MainActor
private final class FakeQuestStore: GroupQuestStoring {
    struct Save {
        let groupId: String
        let quests: [Quest]
    }

    var error: Error?
    private(set) var saves: [Save] = []

    func saveQuests(_ quests: [Quest], groupId: String) async throws {
        if let error { throw error }
        saves.append(Save(groupId: groupId, quests: quests))
    }
}

@MainActor
private final class FakeNewGroupStore: NewGroupStore {
    func joinCodeExists(_ code: String) async throws -> Bool { false }
    func createGroup(_ group: Group) throws -> String { "g_new" }
    func createMembership(_ membership: Membership) throws {}
}

/// (event length in hours, prompts to ask Gemini for)
private let promptCountCases: [(Double, Int)] = [
    (0.5, 1),
    (2, 1),
    (5, 3),
    (16, 8),
    (24 * 30, 8),   // a month-long trip still gets 8; the list repeats
]

// MARK: - Rules

@MainActor
@Suite("Gemini prompts: rules")
struct GroupPromptRuleTests {
    @Test(arguments: promptCountCases)
    func onePromptPerTwoHours(hours: Double, expected: Int) {
        #expect(GroupPrompts.promptCount(for: makeEvent(hours: hours)) == expected)
    }

    @Test func eventThatAlreadyEndedStillAsksForOne() {
        #expect(GroupPrompts.promptCount(for: makeEvent(hours: -1)) == 1)
    }

    @Test func documentIDsArePadded() {
        #expect(GroupPrompts.documentID(order: 1) == "q_01")
        #expect(GroupPrompts.documentID(order: 12) == "q_12")
    }

    @Test func instructionsDescribeTheGroup() {
        let text = GroupPrompts.instructions(name: "Tartan Formal", description: "Friday night at the Union",
                                             mode: "party", count: 3)
        #expect(text.contains("Write 3 prompts"))
        #expect(text.contains("Group name: Tartan Formal"))
        #expect(text.contains("Description: Friday night at the Union"))
        #expect(text.contains("party or night out"))
    }

    @Test func oneShortEventAsksForOnePrompt() {
        let text = GroupPrompts.instructions(name: "Hunt Library cram", description: "", mode: "", count: 1)
        #expect(text.contains("Write 1 prompt for this event"))
    }

    @Test(arguments: [("wedding", "This is a wedding"), ("birthday", "This is a birthday"),
                      ("reunion", "This is a reunion")])
    func newModesGetTheirOwnInstructions(mode: String, expected: String) {
        let text = GroupPrompts.instructions(name: "Saturday", description: "", mode: mode, count: 3)
        #expect(text.contains(expected))
    }

    @Test func travelGroupsGetTripPrompts() {
        let text = GroupPrompts.instructions(name: "Pittsburgh Weekend", description: "", mode: "travel", count: 2)
        #expect(text.contains("This is a trip"))
        #expect(text.contains("Description: (none)"))
    }

    @Test func geminiJSONDecodes() throws {
        let json = #"{"quests":[{"prompt":"Snap the host","checkable":false},{"prompt":"Find something blue","checkable":true}]}"#
        let ideas = try JSONDecoder().decode(QuestIdeas.self, from: Data(json.utf8))
        #expect(ideas.quests == [idea("Snap the host"), idea("Find something blue", checkable: true)])
    }

    @Test func cleanedTrimsAndDropsEmptyLongAndRepeatedPrompts() {
        let tooLong = "Take a photo of " + String(repeating: "a", count: GroupPrompts.maxLength)
        let ideas = [
            idea("  \"Snap the host\" "),
            idea(""),
            idea("snap the host"),
            idea(tooLong),
            idea("Find the coziest corner", checkable: true),
            idea("Capture the dance floor"),
        ]
        let cleaned = GroupPrompts.cleaned(ideas, count: 2)
        #expect(cleaned == [idea("Snap the host"), idea("Find the coziest corner", checkable: true)])
    }

    @Test func scheduleGivesEachPromptATwoHourWindow() {
        let quests = GroupPrompts.schedule(threeIdeas, for: makeEvent(hours: 5))

        #expect(quests.map(\.id) == ["q_01", "q_02", "q_03"])
        #expect(quests.map(\.order) == [1, 2, 3])
        #expect(quests.map(\.prompt) == threeIdeas.map(\.prompt))
        #expect(quests.map(\.checkable) == [false, true, false])
        #expect(quests.allSatisfy { $0.source == .gemini })
        #expect(quests.map(\.startsAt) == [start, start.addingTimeInterval(2 * hour), start.addingTimeInterval(4 * hour)])
        #expect(quests.map(\.endsAt) == [start.addingTimeInterval(2 * hour), start.addingTimeInterval(4 * hour),
                                         start.addingTimeInterval(5 * hour)])   // the last one ends at the reveal
    }

    @Test func savedQuestsUseTheSprint3FieldNames() throws {
        let quest = try #require(GroupPrompts.schedule(threeIdeas, for: makeEvent()).first)
        let data = try JSONEncoder().encode(quest)
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])

        #expect(Set(json.keys) == ["prompt", "checkable", "order", "starts_at", "ends_at", "source"])
        #expect(json["source"] as? String == "gemini")

        let decoded = try JSONDecoder().decode(Quest.self, from: data)
        #expect(decoded.id == nil)      // the document ID isn't saved as a field
        #expect(decoded.prompt == quest.prompt)
        #expect(decoded.startsAt == quest.startsAt)
    }

    @Test func scheduleLeavesOutWindowsAfterTheReveal() {
        let quests = GroupPrompts.schedule(threeIdeas, for: makeEvent(hours: 3))
        #expect(quests.map(\.id) == ["q_01", "q_02"])
        #expect(quests.last?.endsAt == start.addingTimeInterval(3 * hour))
    }
}

// MARK: - Modes

@MainActor
@Suite("Group modes")
struct GroupModeTests {
    @Test func savedModesAreRecognized() {
        #expect(GroupMode(stored: "party") == .party)
        #expect(GroupMode(stored: "Travel") == .travel)
        #expect(GroupMode(stored: "vacation") == .travel)     // Sprint 3 playground groups
        #expect(GroupMode(stored: " wedding ") == .wedding)
        #expect(GroupMode(stored: "birthday") == .birthday)
        #expect(GroupMode(stored: "reunion") == .reunion)
        #expect(GroupMode(stored: "") == nil)
    }

    @Test func pickingAModeSavesItsName() {
        #expect(GroupMode.allCases.map(\.rawValue) == ["party", "travel", "wedding", "birthday", "reunion"])
        #expect(GroupMode.allCases.allSatisfy { GroupMode(stored: $0.rawValue) == $0 })
    }

    @Test func everyModeHasADescriptionAndItsOwnPrompts() {
        for mode in GroupMode.allCases {
            #expect(!mode.blurb.isEmpty)
            let prompts = BuiltInQuests.prompts(forMode: mode.rawValue)
            #expect(prompts.count == 12)
            #expect(Set(prompts).count == prompts.count)
            #expect(prompts.allSatisfy { $0.count <= GroupPrompts.maxLength })
        }
        #expect(Set(GroupMode.allCases.map { BuiltInQuests.prompts(forMode: $0.rawValue) }).count == 5)
    }

    @Test func everyModeHasANameAndAnIcon() {
        #expect(GroupMode.allCases.map(\.title) == ["Party", "Travel", "Wedding", "Birthday", "Reunion"])
        #expect(GroupMode.allCases.map(\.systemImage) == ["party.popper", "airplane", "heart", "birthday.cake", "person.3"])
        #expect(GroupMode.allCases.map(\.id) == GroupMode.allCases.map(\.rawValue))
    }

    @Test func editingAGroupWithNoModeSavesParty() {
        // Edit Group shows Party for a group with no mode, so it should save Party too.
        #expect(EditGroupViewModel(group: makeEvent(mode: ""), saveGroup: { _ in }).mode == "party")
        #expect(EditGroupViewModel(group: makeEvent(mode: "vacation"), saveGroup: { _ in }).mode == "vacation")
        #expect(EditGroupViewModel(group: makeEvent(mode: "wedding"), saveGroup: { _ in }).mode == "wedding")
    }
}

// MARK: - Camera

@MainActor
@Suite("Gemini prompts: on the camera")
struct GroupPromptCameraTests {
    @Test func showsTheGeminiPromptForThisWindow() throws {
        let event = makeEvent(hours: 5)
        let stored = GroupPrompts.schedule(threeIdeas, for: event)

        let quest = try #require(GroupPrompts.currentQuest(stored: stored, group: event, at: start.addingTimeInterval(3 * hour)))
        #expect(quest.id == "q_02")
        #expect(quest.prompt == "Take a photo of someone in tartan")
        #expect(quest.endsAt == start.addingTimeInterval(4 * hour))
        #expect(quest.source == .group)
    }

    @Test func longEventsRepeatTheList() throws {
        let event = makeEvent(hours: 24)
        let stored = GroupPrompts.schedule(Array(threeIdeas.prefix(2)), for: event)   // covers the first 4 hours

        let third = try #require(GroupPrompts.currentQuest(stored: stored, group: event, at: start.addingTimeInterval(5 * hour)))
        #expect(third.id == "q_01")
        #expect(third.endsAt == start.addingTimeInterval(6 * hour))

        let fourth = try #require(GroupPrompts.currentQuest(stored: stored, group: event, at: start.addingTimeInterval(7 * hour)))
        #expect(fourth.id == "q_02")
    }

    @Test func groupWithoutGeminiPromptsUsesBuiltInOnes() {
        let event = makeEvent(hours: 5)
        let date = start.addingTimeInterval(hour)
        #expect(GroupPrompts.currentQuest(stored: [], group: event, at: date) == BuiltInQuests.quest(for: event, at: date))
    }

    @Test func handAddedQuestsDontRepeat() throws {
        let event = makeEvent(hours: 5)
        let statue = Quest(id: "q_test", prompt: "Take a photo of a statue", checkable: false, order: 1,
                           startsAt: start, endsAt: start.addingTimeInterval(hour), source: .bank)

        let during = try #require(GroupPrompts.currentQuest(stored: [statue], group: event, at: start.addingTimeInterval(0.5 * hour)))
        #expect(during.id == "q_test")

        let after = try #require(GroupPrompts.currentQuest(stored: [statue], group: event, at: start.addingTimeInterval(2.5 * hour)))
        #expect(after.source == .builtIn)
    }

    @Test func endMovedEarlierCapsTheTimeLeft() throws {
        let stored = GroupPrompts.schedule(threeIdeas, for: makeEvent(hours: 5))
        let edited = makeEvent(hours: 3)    // Edit Group moved the reveal from +5 hr to +3 hr

        let quest = try #require(GroupPrompts.currentQuest(stored: stored, group: edited, at: start.addingTimeInterval(2.5 * hour)))
        #expect(quest.id == "q_02")
        #expect(quest.endsAt == edited.revealAt)
    }

    @Test func noPromptOnceTheEventEnds() {
        let event = makeEvent(hours: 5)
        let stored = GroupPrompts.schedule(threeIdeas, for: event)
        #expect(GroupPrompts.currentQuest(stored: stored, group: event, at: event.revealAt) == nil)
    }

    @Test func choicesAreTheGeminiPromptsInOrder() {
        let event = makeEvent(hours: 5)
        let stored = GroupPrompts.schedule(threeIdeas, for: event).reversed()
        let choices = GroupPrompts.choices(stored: Array(stored), group: event)
        #expect(choices.map(\.id) == ["q_01", "q_02", "q_03"])
        #expect(choices.map(\.prompt) == threeIdeas.map(\.prompt))
    }

    @Test func choicesFallBackToTheBuiltInList() {
        let choices = GroupPrompts.choices(stored: [], group: makeEvent(mode: "party"))
        #expect(choices.map(\.prompt) == BuiltInQuests.party)
        #expect(choices.first?.id == "builtin-party-0")
        #expect(choices.allSatisfy { $0.source == .builtIn })
    }
}

// MARK: - Service

@MainActor
@Suite("Gemini prompts: writing them")
struct GroupPromptServiceTests {
    @Test func savesTheScheduledPromptsForTheGroup() async throws {
        let writer = FakePromptWriter(threeIdeas + [idea("Snap one more than we asked for")])
        let store = FakeQuestStore()
        let service = GroupPromptService(writer: writer, store: store)

        let saved = try await service.writePrompts(for: makeEvent(mode: "party", hours: 5))

        let request = try #require(writer.requests.first)
        #expect(request.name == "Tartan Formal")
        #expect(request.description == "Friday night at the Union")
        #expect(request.mode == "party")
        #expect(request.count == 3)

        let save = try #require(store.saves.first)
        #expect(store.saves.count == 1)
        #expect(save.groupId == "g_tartan")
        #expect(save.quests.map(\.id) == ["q_01", "q_02", "q_03"])
        #expect(saved.map(\.prompt) == threeIdeas.map(\.prompt))
    }

    @Test func groupWithoutAnIDIsNotSentToGemini() async {
        let writer = FakePromptWriter()
        let store = FakeQuestStore()
        let service = GroupPromptService(writer: writer, store: store)

        await #expect(throws: GroupPromptError.missingGroupID) {
            try await service.writePrompts(for: makeEvent(id: nil))
        }
        #expect(writer.requests.isEmpty)
        #expect(store.saves.isEmpty)
    }

    @Test func unusablePromptsSaveNothing() async {
        let store = FakeQuestStore()
        let service = GroupPromptService(writer: FakePromptWriter([idea(""), idea("   ")]), store: store)

        await #expect(throws: GroupPromptError.noUsablePrompts) {
            try await service.writePrompts(for: makeEvent())
        }
        #expect(store.saves.isEmpty)
    }

    @Test func endedEventIsNotSentToGemini() async {
        let writer = FakePromptWriter()
        let store = FakeQuestStore()
        let service = GroupPromptService(writer: writer, store: store)

        await #expect(throws: GroupPromptError.eventOver) {
            try await service.writePrompts(for: makeEvent(hours: -1))
        }
        #expect(writer.requests.isEmpty)
        #expect(store.saves.isEmpty)
    }

    @Test func newGroupDoesntWaitLongForASlowGemini() async {
        let writer = FakePromptWriter()
        writer.delay = .seconds(5)
        let service = GroupPromptService(writer: writer, store: FakeQuestStore())

        let clock = ContinuousClock()
        let elapsed = await clock.measure {
            await service.writePromptsForNewGroup(makeEvent(), waitingUpTo: 0.2)
        }
        #expect(elapsed < .seconds(2))
    }

    @Test func cancelledWaitStopsRightAway() async {
        let writer = FakePromptWriter()
        writer.delay = .seconds(5)
        let service = GroupPromptService(writer: writer, store: FakeQuestStore())

        let clock = ContinuousClock()
        let elapsed = await clock.measure {
            let wait = Task { await service.writePromptsForNewGroup(makeEvent(), waitingUpTo: 5) }
            wait.cancel()
            await wait.value
        }
        #expect(elapsed < .seconds(2))
    }

    @Test func errorsSayWhatWentWrong() {
        #expect(GroupPromptError.missingGroupID.errorDescription == "The group has no ID yet, so its prompts can't be saved.")
        #expect(GroupPromptError.emptyReply.errorDescription == "Gemini didn't send any prompts back.")
        #expect(GroupPromptError.noUsablePrompts.errorDescription == "None of Gemini's prompts could be used.")
        #expect(GroupPromptError.eventOver.errorDescription == "The event has already ended, so it doesn't need prompts.")
    }

    @Test func newGroupKeepsGoingWhenGeminiFails() async {
        let writer = FakePromptWriter()
        writer.error = FakeError()
        let store = FakeQuestStore()
        let service = GroupPromptService(writer: writer, store: store)

        await service.writePromptsForNewGroup(makeEvent(), waitingUpTo: 2)

        #expect(writer.requests.count == 1)
        #expect(store.saves.isEmpty)
    }
}

// MARK: - Create Group hands the new group to Gemini

@MainActor
@Suite("Gemini prompts: Create Group")
struct NewGroupPromptTests {
    @Test func createdGroupHasItsFirestoreID() async throws {
        let viewModel = NewGroupViewModel(store: FakeNewGroupStore(), joinCodeGenerator: { _ in "ABC234" })
        viewModel.name = "Tartan Formal"
        viewModel.description = "Friday night at the Union"
        viewModel.mode = "party"

        #expect(await viewModel.createGroup(for: "u_michael"))

        let group = try #require(viewModel.createdGroup)
        #expect(group.id == "g_new")
        #expect(group.name == "Tartan Formal")
        #expect(group.mode == "party")
        #expect(group.joinCode == "ABC234")
    }

    @Test func failedCreateLeavesNoGroupForGemini() async {
        let viewModel = NewGroupViewModel(store: FakeNewGroupStore(), joinCodeGenerator: { _ in "ABC234" })
        #expect(!(await viewModel.createGroup(for: nil)))
        #expect(viewModel.createdGroup == nil)
    }
}

// MARK: - Swiping through revealed photos

@MainActor
@Suite("Photo viewer")
struct PhotoViewerTests {
    private let photos = ["p1", "p2", "p3"].map {
        GroupPhoto(id: $0, photoAsset: "groups/g_tartan/photos/\($0).jpg", groupId: "g_tartan",
                   photographerId: "u_michael", capturedAt: start)
    }

    @Test func showsWhereYouAreInTheAlbum() {
        #expect(PhotoPosition.text(for: "p1", in: photos) == "1 of 3")
        #expect(PhotoPosition.text(for: "p3", in: photos) == "3 of 3")
    }

    @Test func unknownPhotoShowsNoPosition() {
        #expect(PhotoPosition.text(for: "p9", in: photos) == nil)
        #expect(PhotoPosition.text(for: nil, in: photos) == nil)
    }
}
