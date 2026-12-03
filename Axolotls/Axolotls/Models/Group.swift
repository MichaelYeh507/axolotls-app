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

// MARK: On This Day
extension Group {
    /// How many whole years ago this group ended, if it ended on today's month and day
    /// in an earlier year; nil otherwise. Groups that ended on Feb 29 show up on Feb 28
    /// in years that don't have a Feb 29.
    func yearsAgoToday(on date: Date = Date(), calendar: Calendar = .current) -> Int? {
        let ended = calendar.dateComponents([.year, .month, .day], from: revealAt)
        let today = calendar.dateComponents([.year, .month, .day], from: date)
        guard let endYear = ended.year, let endMonth = ended.month, let endDay = ended.day,
              let year = today.year, let month = today.month, let day = today.day
        else { return nil }

        let years = year - endYear
        guard years >= 1 else { return nil }

        if endMonth == month && endDay == day {
            return years
        }

        // Leap-day groups: celebrate on Feb 28 when this year has no Feb 29.
        let isLeapYear = (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
        if endMonth == 2 && endDay == 29 && !isLeapYear && month == 2 && day == 28 {
            return years
        }
        return nil
    }

    /// Archived groups whose anniversary is today, most recent anniversary first.
    static func onThisDay(_ groups: [Group], on date: Date = Date(), calendar: Calendar = .current) -> [Group] {
        groups
            .filter { $0.yearsAgoToday(on: date, calendar: calendar) != nil }
            .sorted { $0.revealAt > $1.revealAt }
    }

    /// "1 year ago" / "3 years ago"
    static func yearsAgoText(_ years: Int) -> String {
        years == 1 ? "1 year ago" : "\(years) years ago"
    }
}
