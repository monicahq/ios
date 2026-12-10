// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

struct SearchTextTests {
    /// The parts of a text set in bold, in order.
    private func bold(_ text: AttributedString) -> [String] {
        text.runs
            .filter { $0.inlinePresentationIntent == .stronglyEmphasized }
            .map { String(text[$0.range].characters) }
    }

    // MARK: Words

    @Test func `the words of a text are what lies between spaces`() {
        #expect(searchWords("  schrute \t farms ") == ["schrute", "farms"])
        #expect(searchWords("   ").isEmpty)
        #expect(searchWords("").isEmpty)
    }

    @Test(arguments: [
        ("d", false), (" d ", false), ("d.", false), ("..", false), ("", false),
        ("dw", true), ("42", true), ("é1", true), ("d w", true),
    ])
    func `a text is searched from two letters or digits`(text: String, isSearched: Bool) {
        #expect(isLongEnough(text) == isSearched)
    }

    // MARK: Matching

    @Test func `every word must be found, in any order, ignoring case and accents`() {
        let fields = ["Élodie Martin", "elodie@example.com"]

        #expect(matchesEveryWord(["martin", "elodie"], in: fields))
        #expect(matchesEveryWord(["EXAMPLE"], in: fields))
        #expect(!matchesEveryWord(["elodie", "dupont"], in: fields))
        #expect(matchesEveryWord([], in: fields))
    }

    // MARK: Bold

    @Test func `the words typed are set in bold wherever they appear`() {
        let text = highlighted("Schrute Farms, Schrute Inc.", words: ["schrute", "farms"])

        #expect(bold(text) == ["Schrute", "Farms", "Schrute"])
        #expect(String(text.characters) == "Schrute Farms, Schrute Inc.")
    }

    @Test func `accents do not stop a word from being set in bold`() {
        #expect(bold(highlighted("Élodie Martin", words: ["elodie"])) == ["Élodie"])
    }

    @Test func `nothing is bold when no word is found`() {
        #expect(bold(highlighted("Dwight Schrute", words: ["farms"])).isEmpty)
        #expect(bold(highlighted("Dwight Schrute", words: [])).isEmpty)
    }

    // MARK: VoiceOver

    private let english = Locale(identifier: "en")

    private func person(
        _ name: String = "Dwight Schrute", archived: Bool = false, vault: String = "Dunder Mifflin", matched: Match? = nil
    ) -> PersonFound {
        PersonFound(id: "dwight", name: name, vaultID: "work", vaultName: vault, isArchived: archived, matched: matched)
    }

    @Test func `a person found by their name is read by name only`() {
        #expect(rowLabel(person(), showsVault: false, locale: english) == "Dwight Schrute")
    }

    @Test func `an archived person found in a value of another vault is read in full`() {
        let found = person(archived: true, matched: Match(label: "Employer", excerpt: "Schrute Farms"))

        #expect(rowLabel(found, showsVault: true, locale: english)
            == "Dwight Schrute, Archived, Vault Dunder Mifflin, Found in Employer: Schrute Farms")
    }

    @Test func `a person found in a link is read with its label only`() {
        let found = person(vault: "", matched: Match(label: "Brother", excerpt: nil))

        #expect(rowLabel(found, showsVault: true, locale: english) == "Dwight Schrute, Found in Brother")
    }

    @Test func `the row is read in the screen's language`() {
        let found = person(archived: true, matched: Match(label: "Employeur", excerpt: "Schrute Farms"))

        #expect(rowLabel(found, showsVault: true, locale: Locale(identifier: "fr"))
            == "Dwight Schrute, Archivé, Coffre Dunder Mifflin, Trouvé dans Employeur : Schrute Farms")
    }

    @Test func `somebody without a name is an unnamed contact`() {
        #expect(shownName("  ", locale: english) == "Unnamed contact")
        #expect(shownName("Pam", locale: english) == "Pam")
    }

    @Test func `the matched line gives the label and its text`() {
        #expect(matchedLine(Match(label: "Employer", excerpt: "Schrute Farms")) == "Employer · Schrute Farms")
        #expect(matchedLine(Match(label: "Brother", excerpt: nil)) == "Brother")
    }

    // MARK: Offline

    private func kept(_ name: String, vault: String = "work", nickname: String? = nil, detail: String? = nil) -> KeptPerson {
        KeptPerson(
            vaultID: vault,
            row: ContactRow(
                id: name.lowercased().filter(\.isLetter), name: name, nickname: nickname, isFavourite: false, isPartial: false,
                isMe: false, detail: detail, lastSpoke: nil, hasPhoto: false
            )
        )
    }

    @Test func `offline, the name, nickname and second line are searched, sorted by name`() {
        let people = [
            kept("Pam Beesly", detail: "pam@dundermifflin.com"),
            kept("Andy Bernard", nickname: "Nard Dog", detail: "andy@dundermifflin.com"),
            kept("Élodie Martin"),
        ]

        #expect(offlineMatches(people, words: ["dundermifflin"], vaultNames: [:]).map(\.name) == ["Andy Bernard", "Pam Beesly"])
        #expect(offlineMatches(people, words: ["dog", "nard"], vaultNames: [:]).map(\.name) == ["Andy Bernard"])
        #expect(offlineMatches(people, words: ["elodie"], vaultNames: [:]).map(\.name) == ["Élodie Martin"])
        #expect(offlineMatches(people, words: ["farms"], vaultNames: [:]).isEmpty)
    }

    @Test func `offline, a person is found once, with their vault, never said archived nor where`() {
        let people = [kept("Pam Beesly", vault: "family"), kept("Pam Beesly", vault: "family"), kept("Pam Halpert", vault: "gone")]

        let found = offlineMatches(people, words: ["pam"], vaultNames: ["family": "Family"])

        #expect(found == [
            PersonFound(id: "pambeesly", name: "Pam Beesly", vaultID: "family", vaultName: "Family", isArchived: false, matched: nil),
            PersonFound(id: "pamhalpert", name: "Pam Halpert", vaultID: "gone", vaultName: "", isArchived: false, matched: nil),
        ])
    }
}
