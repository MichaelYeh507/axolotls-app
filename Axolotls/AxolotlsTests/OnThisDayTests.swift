//
//  OnThisDayTests.swift
//  Axolotls
//

import Foundation
import Testing
@testable import Axolotls

struct OnThisDayTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func group(id: String = "g", endedOn revealAt: Date) -> Group {
        Group(id: id, name: "Trip", description: "", mode: "party",
              createdAt: revealAt, revealAt: revealAt, joinCode: "ABC234")
    }

    @Test func matchesSameDayInEarlierYears() {
        let today = date(2026, 12, 3)
        #expect(group(endedOn: date(2025, 12, 3, hour: 23)).yearsAgoToday(on: today, calendar: calendar) == 1)
        #expect(group(endedOn: date(2023, 12, 3, hour: 1)).yearsAgoToday(on: today, calendar: calendar) == 3)
    }

    @Test func ignoresOtherDaysAndThisYear() {
        let today = date(2026, 12, 3)
        #expect(group(endedOn: date(2025, 12, 2)).yearsAgoToday(on: today, calendar: calendar) == nil)
        #expect(group(endedOn: date(2025, 11, 3)).yearsAgoToday(on: today, calendar: calendar) == nil)
        #expect(group(endedOn: date(2026, 12, 3)).yearsAgoToday(on: today, calendar: calendar) == nil)
    }

    @Test func leapDayGroupsShowOnFeb28InNonLeapYears() {
        let leapDay = group(endedOn: date(2024, 2, 29))
        #expect(leapDay.yearsAgoToday(on: date(2025, 2, 28), calendar: calendar) == 1)
        #expect(leapDay.yearsAgoToday(on: date(2028, 2, 28), calendar: calendar) == nil)
        #expect(leapDay.yearsAgoToday(on: date(2028, 2, 29), calendar: calendar) == 4)
    }

    @Test func onThisDayListsMostRecentFirst() {
        let today = date(2026, 12, 3)
        let groups = [
            group(id: "three", endedOn: date(2023, 12, 3)),
            group(id: "other", endedOn: date(2025, 6, 1)),
            group(id: "one", endedOn: date(2025, 12, 3)),
        ]
        #expect(Group.onThisDay(groups, on: today, calendar: calendar).map(\.id) == ["one", "three"])
    }

    @Test func yearsAgoTextPluralizes() {
        #expect(Group.yearsAgoText(1) == "1 year ago")
        #expect(Group.yearsAgoText(2) == "2 years ago")
    }
}
