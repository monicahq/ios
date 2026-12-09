// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

struct RelativeTimeTests {
    struct Case: Sendable {
        let language: String
        let age: TimeInterval
        let text: String
    }

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test(arguments: [
        Case(language: "en", age: 5 * 60, text: "5 minutes ago"),
        Case(language: "en", age: 2 * 3600, text: "2 hours ago"),
        Case(language: "en", age: 24 * 3600, text: "yesterday"),
        Case(language: "en", age: 3 * 24 * 3600, text: "3 days ago"),
        Case(language: "fr", age: 2 * 3600, text: "il y a 2 heures"),
        Case(language: "fr", age: 24 * 3600, text: "hier"),
        Case(language: "fr", age: 3 * 24 * 3600, text: "il y a 3 jours"),
    ])
    func `says how long ago, in the person's language`(example: Case) {
        let shown = relativeTime(now.addingTimeInterval(-example.age), now: now, locale: Locale(identifier: example.language))

        #expect(shown == example.text)
    }

    @Test(arguments: [0, 30, -3600] as [TimeInterval])
    func `under a minute ago, or in the future, is now`(age: TimeInterval) {
        let date = now.addingTimeInterval(-age)

        #expect(relativeTime(date, now: now, locale: Locale(identifier: "en")) == "now")
        #expect(relativeTime(date, now: now, locale: Locale(identifier: "fr")) == "maintenant")
    }

    @Test func `the app's texts in the person's language, English otherwise`() {
        #expect(localizedBundle(for: Locale(identifier: "fr"))
            .localizedString(forKey: "stale_notice_gone", value: nil, table: nil) == "À jour.")
        #expect(localizedBundle(for: Locale(identifier: "ja"))
            .localizedString(forKey: "stale_notice_gone", value: nil, table: nil) == "Up to date.")
    }
}

struct RelativeDayTests {
    struct Case: Sendable {
        let language: String
        let days: Int
        let text: String
    }

    private let today = Day(year: 2026, month: 12, day: 2)

    private func day(_ offset: Int) -> Day {
        Day(today.date?.addingTimeInterval(TimeInterval(offset) * 86400) ?? .now, calendar: Day.calendar)
    }

    @Test(arguments: [
        Case(language: "en", days: 0, text: "Today"),
        Case(language: "en", days: -1, text: "Yesterday"),
        Case(language: "en", days: 1, text: "Tomorrow"),
        Case(language: "en", days: 8, text: "In 8 days"),
        Case(language: "en", days: 45, text: "Next month"),
        Case(language: "en", days: 4, text: "In 4 days"),
        Case(language: "en", days: -3, text: "3 days ago"),
        Case(language: "en", days: -14, text: "2 weeks ago"),
        Case(language: "en", days: -62, text: "2 months ago"),
        Case(language: "en", days: -800, text: "2 years ago"),
        Case(language: "fr", days: 0, text: "Aujourd’hui"),
        Case(language: "fr", days: -1, text: "Hier"),
        Case(language: "fr", days: -3, text: "Il y a 3 jours"),
        Case(language: "fr", days: 4, text: "Dans 4 jours"),
    ])
    func `says how far a day is, in the person's language`(example: Case) {
        #expect(relativeDay(day(example.days), today: today, locale: Locale(identifier: example.language)) == example.text)
    }

    @Test func `counts calendar days, whatever the hour`() {
        let yesterdayLate = Day(year: 2026, month: 12, day: 1)

        #expect(relativeDay(yesterdayLate, today: today, locale: Locale(identifier: "en")) == "Yesterday")
    }

    @Test func `a life event known to the day is relative`() {
        #expect(lifeEventWhen(day(-3), precision: .day, today: today, locale: Locale(identifier: "en")) == "3 days ago")
    }

    @Test(arguments: [("en", "March 2024"), ("fr", "mars 2024")])
    func `a life event known to the month shows the month and year`(language: String, text: String) {
        let march = Day(year: 2024, month: 3, day: 1)

        #expect(lifeEventWhen(march, precision: .month, today: today, locale: Locale(identifier: language)) == text)
    }

    @Test func `a life event known to the year or decade shows the year, and unknown shows nothing`() {
        let day = Day(year: 1990, month: 1, day: 1)
        let english = Locale(identifier: "en")

        #expect(lifeEventWhen(day, precision: .year, today: today, locale: english) == "1990")
        #expect(lifeEventWhen(day, precision: .decade, today: today, locale: english) == "1990")
        #expect(lifeEventWhen(day, precision: .unknown, today: today, locale: english) == "")
    }
}

struct ShortElapsedTests {
    private let today = Day(year: 2026, month: 12, day: 2)

    @Test(arguments: [
        (0, "en_US", "Today"), (3, "en_US", "3d"), (14, "en_US", "2w"), (45, "en_US", "1mo"), (400, "en_US", "1y"),
        (0, "fr_FR", "Aujourd’hui"), (3, "fr_FR", "3j"), (14, "fr_FR", "2sem"), (45, "fr_FR", "1m"), (400, "fr_FR", "1a"),
    ])
    func `says how long ago in its shortest form`(daysAgo: Int, locale: String, expected: String) throws {
        let start = try #require(today.date)
        let date = try #require(Day.calendar.date(byAdding: .day, value: -daysAgo, to: start))
        let day = Day(date, calendar: Day.calendar)

        #expect(shortElapsed(day, today: today, locale: Locale(identifier: locale)) == expected)
    }

    @Test func `a day after today is today`() {
        #expect(shortElapsed(Day(year: 2026, month: 12, day: 5), today: today, locale: Locale(identifier: "en_US")) == "Today")
    }
}
