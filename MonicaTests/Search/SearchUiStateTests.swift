// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

struct SearchUiStateTests {
    private let english = Locale(identifier: "en")
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func person(_ id: String) -> PersonFound {
        PersonFound(id: id, name: id, vaultID: "work", vaultName: "Work", isArchived: false, matched: nil)
    }

    private func state(_ phase: SearchPhase, query: String = " farms ", scope: SearchScope = .vault) -> SearchUiState {
        var state = SearchUiState(vaultID: "work", query: query, scope: scope, phase: phase)
        state.answered = Answered(query: query, scope: scope, date: now)
        return state
    }

    @Test func `the words typed are what is set in bold`() {
        #expect(state(.idle, query: " schrute  farms ").words == ["schrute", "farms"])
    }

    @Test func `more people can be asked only from the instance's answer with a next page`() {
        var found = state(.found(people: [person("a")], total: 30, nextPage: 2))
        #expect(found.hasMore)

        found.isLoadingMore = true
        #expect(!found.hasMore)
        found.isLoadingMore = false
        found.pageFailed = .unreachable
        #expect(!found.hasMore)

        #expect(!state(.found(people: [person("a")], total: 1, nextPage: nil)).hasMore)
        #expect(!state(.offline(people: [person("a")], since: now)).hasMore)
    }

    @Test func `the count line says how many, for which words and where`() {
        #expect(state(.found(people: [person("a")], total: 1, nextPage: nil)).countLine(locale: english)
            == "1 result for “farms” in this vault")
        #expect(state(.found(people: [person("a")], total: 31, nextPage: 2), scope: .account).countLine(locale: english)
            == "31 results for “farms” in every vault")
        #expect(state(.nothing).countLine(locale: english) == nil)
    }

    @Test func `the count line is in the screen's language`() {
        let french = Locale(identifier: "fr")

        #expect(state(.found(people: [person("a")], total: 1, nextPage: nil)).countLine(locale: french)
            == "1 résultat pour « farms » dans ce coffre")
        #expect(state(.found(people: [person("a")], total: 3, nextPage: nil), scope: .account).countLine(locale: french)
            == "3 résultats pour « farms » dans tous les coffres")
    }

    @Test func `only every vault shows each person's vault`() {
        #expect(!state(.idle).showsVault)
        #expect(state(.idle, scope: .account).showsVault)
    }

    @Test func `nothing found says so, with the hint of the scope`() {
        #expect(state(.nothing).nothingTitle(locale: english) == "Nothing matches “farms”")
        #expect(state(.nothing).nothingHint.key == "search_nothing_hint_vault")
        #expect(state(.nothing, scope: .account).nothingHint.key == "search_nothing_hint_account")
    }

    @Test func `the people shown are the instance's or the copy's`() {
        #expect(state(.found(people: [person("a")], total: 1, nextPage: nil)).people == [person("a")])
        #expect(state(.offline(people: [person("b")], since: now)).people == [person("b")])
        #expect(state(.nothing).people.isEmpty)
    }

    @Test func `each phase has what VoiceOver says when it comes`() {
        func said(_ phase: SearchPhase, scope: SearchScope = .vault) -> String? {
            state(phase, scope: scope).announcement(locale: english)
        }

        #expect(said(.idle) == "Nothing searched yet")
        #expect(said(.tooShort) == "Type at least two letters or digits to search.")
        #expect(said(.searching) == nil)
        #expect(said(.found(people: [person("a")], total: 2, nextPage: nil)) == "2 results for “farms” in this vault")
        #expect(said(.nothing) == "Nothing matches “farms”")
        #expect(said(.needsConnection) == "Searching needs a connection.")
        #expect(said(.unavailable) == "Search is unavailable right now")
        #expect(said(.failed(.notAllowed)) == localizedText("auth_error_not_allowed", locale: english))
    }

    @Test func `offline, VoiceOver says the results are partial and since when`() {
        let since = now.addingTimeInterval(-3 * 3600)
        let notice = offlineNotice(since: since, now: now, locale: english)

        #expect(notice.hasPrefix("Offline: only the names and details of the people kept on this iPhone are searched."))
        #expect(notice.contains("3 hours ago"))
        #expect(state(.offline(people: [person("a")], since: since)).announcement(locale: english) == notice)
        #expect(state(.offline(people: [], since: since)).announcement(locale: english)
            == "\(notice) Nobody kept on this iPhone matches “farms”.")
    }
}
