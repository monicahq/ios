// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

struct PreferenceFormatsTests {
    private let utc = TimeZone(secondsFromGMT: 0) ?? .current

    /// 2026-12-10 09:05 UTC, a winter day.
    private let winter = Date(timeIntervalSince1970: 1_796_893_500)
    /// 2026-07-10 09:05 UTC, a summer day.
    private let summer = Date(timeIntervalSince1970: 1_783_674_300)

    // MARK: Examples

    @Test func `the time examples are the web's`() {
        #expect(PreferenceFormats.timeExample(.twentyFour) == "14:00")
        #expect(PreferenceFormats.timeExample(.twelve) == "2:00 PM")
    }

    @Test func `the date examples are the 21st of the month`() {
        let examples = DateFormat.allCases.map { PreferenceFormats.dateExample($0, language: "en", now: winter, in: utc) }

        #expect(examples == ["21/12/2026", "12/21/2026", "2026-12-21", "21 December 2026"])
    }

    @Test func `the date example stays in the month after the 21st`() {
        let thirtieth = winter.addingTimeInterval(20 * 86400)

        #expect(PreferenceFormats.dateExample(.yearFirst, language: "en", now: thirtieth, in: utc) == "2026-12-21")
    }

    @Test func `the spelled-out month is written in the account's language`() {
        #expect(PreferenceFormats.dateExample(.monthSpelled, language: "fr_FR", now: winter, in: utc) == "21 décembre 2026")
        #expect(PreferenceFormats.dateExample(.dayFirst, language: "fr_FR", now: winter, in: utc) == "21/12/2026")
    }

    @Test func `the number examples are the web's`() {
        let examples = NumberFormat.allCases.map(PreferenceFormats.numberExample)

        #expect(examples == ["1,234.56", "1.234,56", "1\u{00A0}234,56", "1234.56"])
    }

    // MARK: Writing a time

    @Test func `a time is written in the person's zone and format`() throws {
        let paris = try #require(TimeZone(identifier: "Europe/Paris"))

        #expect(PreferenceFormats.time(winter, format: .twentyFour, in: paris) == "10:05")
        #expect(PreferenceFormats.time(winter, format: .twelve, in: paris) == "10:05 AM")
        #expect(PreferenceFormats.time(winter.addingTimeInterval(6 * 3600), format: .twelve, in: paris) == "4:05 PM")
    }

    // MARK: Time zones

    @Test func `offsets are written as PHP's P`() {
        #expect(PreferenceFormats.offset(of: "Europe/Paris", at: winter) == "+01:00")
        #expect(PreferenceFormats.offset(of: "Europe/Paris", at: summer) == "+02:00")
        #expect(PreferenceFormats.offset(of: "America/Sao_Paulo", at: winter) == "-03:00")
        #expect(PreferenceFormats.offset(of: "Asia/Kolkata", at: winter) == "+05:30")
        #expect(PreferenceFormats.offset(of: "Europe/London", at: winter) == "+00:00")
        #expect(PreferenceFormats.offset(of: "America/St_Johns", at: winter) == "-03:30")
    }

    @Test func `a zone the phone does not know has no offset nor clock`() {
        #expect(PreferenceFormats.offset(of: "Mars/Olympus", at: winter) == nil)
        #expect(PreferenceFormats.clock(of: "Mars/Olympus", format: .twentyFour, at: winter) == nil)
    }

    @Test func `the clock is the time there`() {
        #expect(PreferenceFormats.clock(of: "Asia/Tokyo", format: .twentyFour, at: winter) == "18:05")
        #expect(PreferenceFormats.clock(of: "America/New_York", format: .twelve, at: winter) == "4:05 AM")
    }

    // MARK: The search

    private let zones = FakeMonica.timezones

    @Test func `a city is found`() {
        #expect(PreferenceFormats.search(zones, query: "lis").map(\.timezone) == ["Europe/Lisbon"])
    }

    @Test func `a country lists its cities`() {
        #expect(PreferenceFormats.search(zones, query: "Portugal").map(\.city) == ["Azores", "Lisbon"])
        #expect(PreferenceFormats.search(zones, query: "united states").map(\.city) == ["Chicago", "Los Angeles", "New York"])
    }

    @Test func `a zone id is found, whatever the case`() {
        #expect(PreferenceFormats.search(zones, query: "ASIA/").map(\.city) == ["Kolkata", "Tokyo"])
    }

    @Test func `an empty query finds nothing, and nothing found is empty`() {
        #expect(PreferenceFormats.search(zones, query: "  ").isEmpty)
        #expect(PreferenceFormats.search(zones, query: "atlantis").isEmpty)
    }

    @Test func `at most eight results show`() {
        #expect(PreferenceFormats.search(zones, query: "e").count == 8)
    }

    // MARK: The preview

    private let english = Language(
        code: "en",
        label: "English",
        region: "",
        dateFormat: .monthFirst,
        numberFormat: .commaDot,
        isDefault: true
    )

    private func preferences(dateFormat: DateFormat? = nil, timezone: String = "Europe/Paris") -> AccountPreferences {
        AccountPreferences(
            locale: nil, timeFormat: .twentyFour, dateFormat: dateFormat, numberFormat: nil, usesReadableAddresses: true,
            showsVaultList: true, timezone: timezone
        )
    }

    @Test func `the preview follows the language when no date format is chosen`() {
        let preview = PreferenceFormats.preview(preferences(), language: english, at: winter)

        #expect(preview == .init(time: "10:05", date: "12/10/2026", language: "English"))
    }

    @Test func `the preview uses the chosen format and the person's zone`() {
        let preview = PreferenceFormats.preview(preferences(dateFormat: .yearFirst, timezone: "Asia/Tokyo"), language: english, at: winter)

        #expect(preview == .init(time: "18:05", date: "2026-12-10", language: "English"))
    }

    @Test func `without a language the code stands in`() {
        var chosen = preferences()
        chosen.locale = "de_DE"

        #expect(PreferenceFormats.preview(chosen, language: nil, at: winter).language == "de_DE")
    }
}
