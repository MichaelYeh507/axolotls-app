//
//  GroupPromptService.swift
//  Axolotls
//
//  Part C (Photos), Version 2. Asks Gemini for a new group's photo prompts and
//  saves them under groups/{groupId}/quests. See GroupPrompts for the rules.
//
//  Gemini is called through Firebase AI Logic, so no API key ships in the app.
//  One-time setup: Firebase console → AI Logic → Get started → Gemini Developer API
//  (see the README). Until that's done, or if Gemini fails for any reason, the
//  group just uses the built-in prompts.
//

import Foundation
import FirebaseFirestore
import FirebaseAILogic

// MARK: - Seams for tests

/// Writes prompt ideas for an event. Tests swap in a fake.
protocol PromptIdeaWriting {
    func promptIdeas(name: String, description: String, mode: String, count: Int) async throws -> [QuestIdea]
}

/// Saves a group's quests. Tests swap in a fake.
protocol GroupQuestStoring {
    func saveQuests(_ quests: [Quest], groupId: String) async throws
}

enum GroupPromptError: LocalizedError, Equatable {
    case missingGroupID
    case emptyReply
    case noUsablePrompts
    case eventOver

    var errorDescription: String? {
        switch self {
        case .missingGroupID: return "The group has no ID yet, so its prompts can't be saved."
        case .emptyReply: return "Gemini didn't send any prompts back."
        case .noUsablePrompts: return "None of Gemini's prompts could be used."
        case .eventOver: return "The event has already ended, so it doesn't need prompts."
        }
    }
}

// MARK: - Gemini

struct GeminiPromptWriter: PromptIdeaWriting {
    /// Same model as the Sprint 3 demo. Stable on Firebase AI Logic, with no shutdown date as of Dec 2026.
    static let modelName = "gemini-3.5-flash-lite"

    func promptIdeas(name: String, description: String, mode: String, count: Int) async throws -> [QuestIdea] {
        // The schema makes Gemini reply with JSON in exactly QuestIdeas' shape.
        let schema = Schema.object(properties: [
            "quests": .array(
                items: .object(properties: [
                    "prompt": .string(description: "One short photo prompt, under 70 characters"),
                    "checkable": .boolean(description: "True if one photo can clearly show it was done"),
                ]),
                minItems: count,
                maxItems: count
            ),
        ])

        let model = FirebaseAI.firebaseAI(backend: .googleAI()).generativeModel(
            modelName: Self.modelName,
            generationConfig: GenerationConfig(responseMIMEType: "application/json", responseSchema: schema)
        )

        let instructions = GroupPrompts.instructions(name: name, description: description, mode: mode, count: count)
        let response = try await model.generateContent(instructions)
        guard let text = response.text, !text.isEmpty else { throw GroupPromptError.emptyReply }

        return try JSONDecoder().decode(QuestIdeas.self, from: Data(text.utf8)).quests
    }
}

// MARK: - Firestore

struct FirestoreGroupQuestStore: GroupQuestStoring {
    /// One batch, so the group gets all of its prompts or none.
    func saveQuests(_ quests: [Quest], groupId: String) async throws {
        let db = Firestore.app
        let questsRef = db.collection("groups").document(groupId).collection("quests")
        let batch = db.batch()
        for quest in quests {
            let questId = quest.id ?? GroupPrompts.documentID(order: quest.order)
            try batch.setData(from: quest, forDocument: questsRef.document(questId))
        }
        try await batch.commit()
    }
}

// MARK: - Service

final class GroupPromptService {
    private let writer: PromptIdeaWriting
    private let store: GroupQuestStoring

    init(writer: PromptIdeaWriting? = nil, store: GroupQuestStoring? = nil) {
        self.writer = writer ?? GeminiPromptWriter()
        self.store = store ?? FirestoreGroupQuestStore()
    }

    /// Asks Gemini for the group's prompts, then saves them. Returns what was saved.
    @discardableResult
    func writePrompts(for group: Group) async throws -> [Quest] {
        guard let groupId = group.id else { throw GroupPromptError.missingGroupID }
        // Checked before asking Gemini, so an end date in the past doesn't cost a request.
        guard group.revealAt > group.createdAt else { throw GroupPromptError.eventOver }

        let count = GroupPrompts.promptCount(for: group)
        let ideas = try await writer.promptIdeas(name: group.name, description: group.description,
                                                 mode: group.mode, count: count)
        let usable = GroupPrompts.cleaned(ideas, count: count)
        guard !usable.isEmpty else { throw GroupPromptError.noUsablePrompts }

        let quests = GroupPrompts.schedule(usable, for: group)
        guard !quests.isEmpty else { throw GroupPromptError.eventOver }

        try await store.saveQuests(quests, groupId: groupId)
        return quests
    }

    /// For Create Group: waits up to `seconds` so the prompts are usually there by the
    /// time the camera opens. If Gemini is slower, it carries on in the background.
    /// Never fails: a group without Gemini prompts uses the built-in ones.
    func writePromptsForNewGroup(_ group: Group, waitingUpTo seconds: Double = 8) async {
        let progress = PromptProgress()
        Task {
            do {
                try await self.writePrompts(for: group)
            } catch {
                print("Gemini prompts for \(group.name) weren't saved: \(error.localizedDescription)")
            }
            progress.isDone = true
        }

        // Awaiting the task itself can't be cut short, so check on it until the deadline.
        let deadline = Date().addingTimeInterval(seconds)
        while !progress.isDone, Date() < deadline {
            // If this wait is cancelled, sleep throws at once; stop instead of spinning.
            do { try await Task.sleep(for: .milliseconds(100)) } catch { break }
        }
    }
}

/// Whether the background prompt-writing has finished.
private final class PromptProgress {
    var isDone = false
}
