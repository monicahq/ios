// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

struct AccountPreferencesTests {
    // MARK: The formats

    @Test func `every format reads the API's values`() {
        #expect(TimeFormat.allCases.map(\.rawValue) == ["24", "12"])
        #expect(DateFormat.allCases.map(\.rawValue) == ["d/m/Y", "m/d/Y", "Y-m-d", "j F Y"])
        #expect(NumberFormat.allCases.map(\.rawValue) == ["comma_dot", "dot_comma", "space_comma", "no_separator"])
    }

    // MARK: The lists

    @Test func `reads the languages the instance offers`() throws {
        let json = #"{"data":[\#(FakeMonica.languages.joined(separator: ","))]}"#

        let languages = try JSONDecoder().decode(ApiList<Language>.self, from: Data(json.utf8)).items

        #expect(languages.map(\.code) == ["de_DE", "en", "fr_FR"])
        #expect(languages[2] == Language(
            code: "fr_FR", label: "Français", region: "France", dateFormat: .dayFirst, numberFormat: .spaceComma, isDefault: false
        ))
        #expect(languages.filter(\.isDefault).map(\.code) == ["en"])
        #expect(languages[2].speechLanguage == "fr-FR")
    }

    @Test func `a format added to the web later reads as the first one`() throws {
        let json = #"{"data":[{"code":"xx","label":"X","date_format":"Y.m.d","number_format":"apostrophe"}]}"#

        let language = try #require(JSONDecoder().decode(ApiList<Language>.self, from: Data(json.utf8)).items.first)

        #expect(language.dateFormat == .dayFirst)
        #expect(language.numberFormat == .commaDot)
        #expect(language.region.isEmpty)
        #expect(!language.isDefault)
    }

    @Test func `reads the time zones, named with or without a country`() throws {
        let json = #"{"data":[{"timezone":"Europe/Lisbon","city":"Lisbon","country":"Portugal"},"#
            + #"{"timezone":"Antarctica/Troll","city":"Troll","country":""}]}"#

        let zones = try JSONDecoder().decode(ApiList<TimeZoneEntry>.self, from: Data(json.utf8)).items

        #expect(zones.map(\.name) == ["Lisbon, Portugal", "Troll"])
        #expect(zones[0].searchText == "lisbon portugal europe/lisbon")
        #expect(zones[0].id == "Europe/Lisbon")
    }

    // MARK: What a choice sends

    private func body(_ change: PreferencesChange) throws -> NSDictionary {
        try #require(JSONSerialization.jsonObject(with: change.body) as? NSDictionary)
    }

    @Test func `each choice sends its one field`() throws {
        #expect(try body(.locale("fr_FR")) == ["locale": "fr_FR"])
        #expect(try body(.timeFormat(.twelve)) == ["time_format": "12"])
        #expect(try body(.dateFormat(.yearFirst)) == ["date_format": "Y-m-d"])
        #expect(try body(.numberFormat(.dotComma)) == ["number_format": "dot_comma"])
        #expect(try body(.readableAddresses(false)) == ["uses_readable_addresses": false])
    }

    @Test func `following the language again sends null`() {
        #expect(String(data: PreferencesChange.dateFormat(nil).body, encoding: .utf8) == #"{"date_format":null}"#)
        #expect(String(data: PreferencesChange.numberFormat(nil).body, encoding: .utf8) == #"{"number_format":null}"#)
    }
}
