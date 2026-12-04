//
//  GroupPrompts.swift
//  Axolotls
//
//  Part C (Photos), Version 2. Photo prompts written by Gemini for each group.
//
//  When a group is created, Gemini writes a short list of prompts that fit the
//  group's name, description and mode. Each one runs for a 2-hour window, the
//  same rhythm as the built-in prompts:
//
//      created ──q_01──┬──q_02──┬──q_03── … ── reveal
//                    +2 hr    +4 hr
//
//  They're saved as groups/{groupId}/quests/q_01, q_02, … For long events
//  (a trip, a whole semester) the list repeats from q_01 once it runs out.
//  A group without Gemini prompts keeps using BuiltInQuests.
//
//  Everything here is plain logic with no Firebase, so it's covered by unit tests.
//

import Foundation

// MARK: - What Gemini returns

/// Gemini's answer for a new group (same shape as the Sprint 3 playground).
struct QuestIdeas: Codable, Equatable {
    var quests: [QuestIdea]
}

struct QuestIdea: Codable, Equatable {
    var prompt: String
    var checkable: Bool     // true when one photo can clearly show it was done
}

// MARK: - Rules

enum GroupPrompts {
    /// How long each prompt runs. Same as the built-in prompts.
    static let window: TimeInterval = BuiltInQuests.window

    /// Gemini writes at most this many prompts; longer events repeat the list.
    static let maxPrompts = 8

    /// Prompts longer than this are dropped (they won't fit on the camera).
    static let maxLength = 90

    /// One prompt per 2-hour window of the event, between 1 and `maxPrompts`.
    static func promptCount(for group: Group) -> Int {
        let length = group.revealAt.timeIntervalSince(group.createdAt)
        guard length > 0 else { return 1 }
        let windows = Int((length / window).rounded(.up))
        return min(max(windows, 1), maxPrompts)
    }

    /// groups/{groupId}/quests/q_01, q_02, … Fixed IDs, so writing twice can't duplicate prompts.
    static func documentID(order: Int) -> String {
        order < 10 ? "q_0\(order)" : "q_\(order)"
    }

    // MARK: Asking Gemini

    /// What we send to Gemini. The reply has to match the schema in GeminiPromptWriter.
    static func instructions(name: String, description: String, mode: String, count: Int) -> String {
        let style: String
        switch BuiltInQuests.modeKey(for: mode) {
        case "party":
            style = "This is a party or night out, so the prompts should get people in the group interacting with each other."
        case "vacation":
            style = "This is a trip, so the prompts should point people at places, food, signs and sights."
        case "wedding":
            style = "This is a wedding, so the prompts should be about the couple, the guests, the toasts, the dancing and the details. Keep them warm and respectful."
        case "birthday":
            style = "This is a birthday, so the prompts should celebrate the birthday person and the friends who came."
        case "reunion":
            style = "This is a reunion, so the prompts should get old friends or family catching up and remembering old times."
        default:
            style = "Mix prompts about the people in the group with prompts about the place."
        }
        let about = description.trimmingCharacters(in: .whitespacesAndNewlines)
        let howMany = count == 1 ? "1 prompt" : "\(count) prompts"

        return """
        You write photo prompts for a group photo app. Friends at the same event each take photos, \
        and the photos stay hidden until the event ends. A prompt is a small, fun suggestion for \
        what to photograph. Following it is optional.

        Write \(howMany) for this event.
        Group name: \(name)
        Description: \(about.isEmpty ? "(none)" : about)
        \(style)

        - Each prompt is one short sentence under 70 characters that starts with a verb, \
        like "Take a photo of…", "Snap…", "Capture…" or "Find…".
        - Make them fit this event. Use details from the name and description when you can.
        - No two prompts should be alike.
        - Keep them kind and safe: nothing dangerous, illegal, or embarrassing for anyone, \
        and nothing that needs strangers in the photo.
        - checkable is true when one photo can clearly show the prompt was done \
        (like "something blue"), and false for subjective ones (like "the funniest face").
        """
    }

    /// Tidies Gemini's prompts: trims spaces and quotes, drops empty, too-long and
    /// repeated ones, and keeps at most `count`.
    static func cleaned(_ ideas: [QuestIdea], count: Int) -> [QuestIdea] {
        var seen = Set<String>()
        var result: [QuestIdea] = []
        for idea in ideas {
            let prompt = idea.prompt
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: "\"“”")))
            guard !prompt.isEmpty, prompt.count <= maxLength else { continue }
            guard seen.insert(prompt.lowercased()).inserted else { continue }
            result.append(QuestIdea(prompt: prompt, checkable: idea.checkable))
            if result.count == count { break }
        }
        return result
    }

    /// Gives each prompt its 2-hour window, starting when the group was created.
    /// Windows that would start after the reveal are left out; the last one ends at the reveal.
    static func schedule(_ ideas: [QuestIdea], for group: Group) -> [Quest] {
        var quests: [Quest] = []
        for (index, idea) in ideas.enumerated() {
            let startsAt = group.createdAt.addingTimeInterval(Double(index) * window)
            guard startsAt < group.revealAt else { break }
            let endsAt = min(startsAt.addingTimeInterval(window), group.revealAt)
            let order = index + 1
            quests.append(Quest(id: documentID(order: order), prompt: idea.prompt, checkable: idea.checkable,
                                order: order, startsAt: startsAt, endsAt: endsAt, source: .gemini))
        }
        return quests
    }

    // MARK: Showing them on the Camera

    /// The prompt for the Camera at `date`, from a group's saved quests:
    ///   1. a quest whose window is running now (Gemini's or one added by hand),
    ///   2. otherwise Gemini's list again from the top, for events longer than the list,
    ///   3. otherwise the built-in prompts.
    /// Nil once the event has ended.
    static func currentQuest(stored: [Quest], group: Group, at date: Date) -> CameraQuest? {
        guard date < group.revealAt else { return nil }
        if let quest = Quest.current(in: stored, at: date) {
            // Edit Group can move the end earlier than the saved windows.
            var shown = CameraQuest(quest: quest)
            shown.endsAt = min(shown.endsAt, group.revealAt)
            return shown
        }
        if let quest = repeatingQuest(from: stored, group: group, at: date) {
            return quest
        }
        return BuiltInQuests.quest(for: group, at: date)
    }

    /// Gemini's prompts in order, repeating every `count` windows. Nil if there are none.
    static func repeatingQuest(from stored: [Quest], group: Group, at date: Date) -> CameraQuest? {
        let prompts = geminiQuests(in: stored)
        guard !prompts.isEmpty, date < group.revealAt else { return nil }

        let elapsed = max(0, date.timeIntervalSince(group.createdAt))
        let windowIndex = Int(elapsed / window)
        let quest = prompts[windowIndex % prompts.count]
        let windowEnd = group.createdAt.addingTimeInterval(Double(windowIndex + 1) * window)

        return CameraQuest(id: quest.id ?? documentID(order: quest.order),
                           prompt: quest.prompt,
                           endsAt: min(windowEnd, group.revealAt),
                           source: .group)
    }

    /// The prompts "New prompt" on the Camera steps through: the group's Gemini prompts,
    /// or the built-in list for its mode if it has none. `endsAt` is filled in by the Camera.
    static func choices(stored: [Quest], group: Group) -> [CameraQuest] {
        let prompts = geminiQuests(in: stored)
        if !prompts.isEmpty {
            return prompts.map(CameraQuest.init(quest:))
        }
        let key = BuiltInQuests.modeKey(for: group.mode)
        return BuiltInQuests.prompts(forMode: group.mode).enumerated().map { index, prompt in
            CameraQuest(id: "builtin-\(key)-\(index)", prompt: prompt, endsAt: group.revealAt, source: .builtIn)
        }
    }

    private static func geminiQuests(in stored: [Quest]) -> [Quest] {
        stored.filter { $0.source == .gemini }.sorted { $0.order < $1.order }
    }
}
