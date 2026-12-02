//
//  Group.swift
//  Axolotls
//
//  Created by Stephanie Reed on 11/5/26.
//

import Foundation
import Observation
import FirebaseFirestore

struct Group: Codable, Identifiable {
    
    // MARK: Fields
    @DocumentID var id: String? // Firebase ID
    var name: String
    var description: String
    var mode: String
    var createdAt: Date
    var revealAt: Date
    var joinCode: String
    
    // MARK: Codable
    enum CodingKeys: String, CodingKey {
        case id
        case name
        case description
        case mode
        case createdAt = "created_at"
        case revealAt = "reveal_at"
        case joinCode = "join_code"
    }
}

// MARK: Archive
extension Group {
    /// How long after a group's event ends (its reveal date) before it moves to the archive.
    static let archiveDelay: TimeInterval = 3 * 24 * 60 * 60

    func isArchived(at date: Date = Date()) -> Bool {
        revealAt.addingTimeInterval(Self.archiveDelay) < date
    }

    /// Case-insensitive name search; an empty query matches everything.
    static func filter(_ groups: [Group], matching query: String) -> [Group] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return groups }
        return groups.filter { $0.name.localizedCaseInsensitiveContains(trimmed) }
    }
}
