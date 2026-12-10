// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

struct ContactTests {
    private let english = Locale(identifier: "en_US")

    private func column(_ source: String, _ values: [String]) -> ContactResource.Column {
        ContactResource.Column(source: source, values: values)
    }

    private func row(_ name: String, nickname: String? = nil) -> ContactRow {
        ContactRow(
            id: name, name: name, nickname: nickname, isFavourite: false, isPartial: false, isMe: false,
            detail: nil, lastSpoke: nil, hasPhoto: false
        )
    }

    // MARK: Second line

    @Test func `the second line is the first value of the first column holding one`() {
        let columns = [
            column("email", []),
            column("phone", ["+1 570 555 0162 (Work)", "+1 570 555 0100"]),
            column("birthday", ["March 14"]),
        ]

        #expect(secondLine(columns: columns) == "+1 570 555 0162 (Work)")
    }

    @Test func `last spoke is never the second line, it has its own place`() {
        #expect(secondLine(columns: [column("last-spoke", ["3 weeks ago"]), column("email", ["a@b.c"])]) == "a@b.c")
        #expect(secondLine(columns: [column("last-spoke", ["3 weeks ago"])]) == nil)
    }

    @Test func `no column holding a value gives no second line`() {
        #expect(secondLine(columns: []) == nil)
        #expect(secondLine(columns: [column("email", []), column("nickname", ["  "])]) == nil)
    }

    // MARK: Index letters

    @Test(arguments: [
        ("Élodie", "E"), ("ben Geller", "B"), ("  Ross", "R"), ("2Pac", "#"), ("", "#"), ("!Bang", "#"), ("さくら", "さ"),
    ])
    func `a name is filed under its first letter, without accents nor case`(name: String, letter: String) {
        #expect(indexLetter(of: name, locale: english) == letter)
    }

    // MARK: Filters

    @Test func `each filter asks the instance for its grouping`() {
        #expect(ContactFilter.allCases.map(\.apiValue) == ["all", "favourites", "names-only"])
    }

    // MARK: Offline search

    @Test func `offline, a name or a nickname is found ignoring case and accents`() {
        #expect(matches(row("Élodie Martin"), query: "elo"))
        #expect(matches(row("Pam Beesly", nickname: "Pammy"), query: "pammy"))
        #expect(matches(row("Ross Geller"), query: " ross "))
        #expect(matches(row("Ross Geller"), query: ""))
        #expect(!matches(row("Ross Geller", nickname: "Ross"), query: "zz"))
    }
}
