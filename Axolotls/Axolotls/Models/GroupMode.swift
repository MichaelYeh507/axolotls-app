//
//  GroupMode.swift
//  Axolotls
//
//  Part C (Photos), Version 2. The kind of event a group is for. It decides
//  what kind of photo prompts the group gets, from Gemini and the built-in lists.
//
//  Sprint 5 user testing: testers didn't understand the old "Travel mode" switch
//  or that it changed the prompts, and asked for birthdays and reunions. So Create
//  and Edit Group now pick one of five modes, each with a short description.
//
//  Stored on the group as text (`mode`): "party", "travel", "wedding", "birthday",
//  "reunion". Older groups may have "vacation" (the Sprint 3 playground) or "".
//

import Foundation

enum GroupMode: String, CaseIterable, Identifiable {
    case party
    case travel
    case wedding
    case birthday
    case reunion

    var id: String { rawValue }

    /// The mode saved on a group, or nil if it isn't one of the five (built-in prompts
    /// then use the general list).
    init?(stored: String) {
        switch stored.trimmingCharacters(in: .whitespaces).lowercased() {
        case "party": self = .party
        case "travel", "vacation": self = .travel
        case "wedding": self = .wedding
        case "birthday": self = .birthday
        case "reunion": self = .reunion
        default: return nil
        }
    }

    var title: String {
        switch self {
        case .party: return "Party"
        case .travel: return "Travel"
        case .wedding: return "Wedding"
        case .birthday: return "Birthday"
        case .reunion: return "Reunion"
        }
    }

    var systemImage: String {
        switch self {
        case .party: return "party.popper"
        case .travel: return "airplane"
        case .wedding: return "heart"
        case .birthday: return "birthday.cake"
        case .reunion: return "person.3"
        }
    }

    /// Shown under each mode on Create and Edit Group.
    var blurb: String {
        switch self {
        case .party: return "A night out. Prompts get your group dancing, mixing and laughing."
        case .travel: return "A trip. Prompts point you at sights, food and signs along the way."
        case .wedding: return "Prompts for the couple, the toasts, the dance floor and the details."
        case .birthday: return "Prompts that celebrate the birthday person: cake, candles and the crew."
        case .reunion: return "Old friends or family. Prompts for catching up and old memories."
        }
    }
}
