//
//  QuestService.swift
//  Axolotls
//
//  Part C (Photos). Finds the prompt to show on the Camera: the group's own
//  quests (Gemini's, Version 2) if it has them, otherwise the built-in prompt
//  for this time. See GroupPrompts for the order things are tried in.
//

import Foundation
import FirebaseFirestore

/// What the Camera needs to show a prompt. Tests swap in a fake.
protocol QuestProviding {
    func currentQuest(for group: Group, at date: Date) async -> CameraQuest?
    /// The prompts "New prompt" steps through on the Camera.
    func promptChoices(for group: Group, at date: Date) async -> [CameraQuest]
}

extension QuestProviding {
    func promptChoices(for group: Group, at date: Date) async -> [CameraQuest] { [] }
}

final class QuestService: QuestProviding {
    private let db: Firestore

    init(db: Firestore = .app) {
        self.db = db
    }

    func currentQuest(for group: Group, at date: Date) async -> CameraQuest? {
        GroupPrompts.currentQuest(stored: await storedQuests(for: group), group: group, at: date)
    }

    func promptChoices(for group: Group, at date: Date) async -> [CameraQuest] {
        GroupPrompts.choices(stored: await storedQuests(for: group), group: group)
    }

    /// The group's saved quests, or none if they can't be read (the Camera then uses built-in prompts).
    private func storedQuests(for group: Group) async -> [Quest] {
        guard let groupId = group.id else { return [] }
        return (try? await groupQuests(groupId: groupId)) ?? []
    }

    /// groups/{groupId}/quests. Documents that don't match `Quest` are skipped.
    func groupQuests(groupId: String) async throws -> [Quest] {
        let snapshot = try await db.collection("groups").document(groupId)
            .collection("quests")
            .getDocuments()

        return snapshot.documents.compactMap { document in
            guard var quest = try? document.data(as: Quest.self) else { return nil }
            quest.id = document.documentID
            return quest
        }
    }
}
