// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

struct PeopleUiStateTests {
    private func row(_ name: String) -> ContactRow {
        ContactRow(
            id: name,
            name: name,
            nickname: nil,
            isFavourite: false,
            isPartial: false,
            isMe: false,
            detail: nil,
            lastSpoke: nil,
            hasPhoto: false
        )
    }

    private func state(_ names: [String]) -> PeopleUiState {
        var state = PeopleUiState()
        state.list = .loaded(rows: names.map(row), total: names.count, staleSince: nil)
        return state
    }

    @Test func `the instance's order is kept, so a letter can come back`() {
        let state = state(["Anna Zed", "Bob Adams", "Alice Young"])

        #expect(state.groups.map(\.letter) == ["A", "B", "A"])
        #expect(state.letters == ["A", "B"])
    }

    @Test func `names that start with no letter are filed under #`() {
        #expect(state(["2Pac", "", "Élodie"]).groups.map(\.letter) == ["#", "E"])
    }

    @Test func `a group keeps its id when a page adds people to it`() {
        var state = state(["Ann", "Bob"])
        let before = state.groups.map(\.id)

        state.list = .loaded(rows: ["Ann", "Bob", "Bill", "Carl"].map(row), total: 4, staleSince: nil)

        #expect(Array(state.groups.map(\.id).prefix(2)) == before)
        #expect(state.groups[1].rows.count == 2)
    }

    @Test func `the index moves letter by letter and stops at the ends`() {
        let state = state(["Ann", "Bob", "Carl"])

        #expect(state.letter(after: "A") == "B")
        #expect(state.letter(after: "C") == "C")
        #expect(state.letter(before: "B") == "A")
        #expect(state.letter(before: "A") == "A")
        #expect(state.letter(after: nil) == "A")
        #expect(state.letter(before: nil) == "A")
    }

    @Test func `the first group of a letter is where the index scrolls`() {
        let state = state(["Anna", "Bob", "Alice"])

        #expect(state.group(for: "A")?.id == "Anna")
        #expect(state.group(for: "B")?.id == "Bob")
        #expect(state.group(for: "Z") == nil)
    }

    @Test func `the list is empty only once answered, and says why`() {
        var state = PeopleUiState()
        #expect(state.empty == nil)

        state.list = .loaded(rows: [], total: 0, staleSince: nil)
        #expect(state.empty == .nobody)

        state.query = "  zz "
        #expect(state.empty == .noResults)
    }
}
