// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

struct PeopleTextTests {
    private let english = Locale(identifier: "en_US")
    private let french = Locale(identifier: "fr_FR")
    private let today = Day(year: 2026, month: 12, day: 2)

    private func row(
        _ name: String = "Carol Willick", detail: String? = "carol@willick.com", lastSpoke: Day? = Day(year: 2026, month: 11, day: 18),
        favourite: Bool = false, partial: Bool = false, me: Bool = false
    ) -> ContactRow {
        ContactRow(
            id: "c", name: name, nickname: nil, isFavourite: favourite, isPartial: partial, isMe: me,
            detail: detail, lastSpoke: lastSpoke, hasPhoto: false
        )
    }

    @Test func `a contact without a name is an unnamed contact`() {
        #expect(row("  ").shownName(locale: english) == "Unnamed contact")
        #expect(row("").shownName(locale: french) == "Contact sans nom")
        #expect(row("Gunther").shownName(locale: english) == "Gunther")
    }

    @Test func `a partial contact's second line says so first`() {
        #expect(row(detail: "Neighbour", partial: true).shownDetail(locale: english) == "Partial contact · Neighbour")
        #expect(row(detail: nil, partial: true).shownDetail(locale: french) == "Contact partiel")
        #expect(row(detail: "a@b.c").shownDetail(locale: english) == "a@b.c")
        #expect(row(detail: nil).shownDetail(locale: english) == nil)
    }

    @Test func `last spoke is short, a dash when never, nothing for oneself`() {
        #expect(row().shownLastSpoke(today: today, locale: english) == "2w")
        #expect(row(lastSpoke: nil).shownLastSpoke(today: today, locale: english) == "—")
        #expect(row(me: true).shownLastSpoke(today: today, locale: english) == nil)
    }

    @Test func `VoiceOver reads the row in the order it is drawn`() {
        #expect(row(favourite: true).spokenLabel(today: today, locale: english)
            == "Carol Willick, Favourite, carol@willick.com, Last spoke 2 weeks ago")
        #expect(row("Mr. Heckles", detail: "Neighbour", lastSpoke: nil, partial: true).spokenLabel(today: today, locale: english)
            == "Mr. Heckles, Partial contact · Neighbour, Last spoke: Never")
        #expect(row("Regis Freyd", detail: nil, lastSpoke: nil, me: true).spokenLabel(today: today, locale: english)
            == "Regis Freyd, Me")
        #expect(row(lastSpoke: today).spokenLabel(today: today, locale: english)
            == "Carol Willick, carol@willick.com, Last spoke Today")
    }

    @Test func `VoiceOver reads it in French too`() {
        #expect(row(favourite: true).spokenLabel(today: today, locale: french)
            == "Carol Willick, Favori, carol@willick.com, Dernier échange il y a 2 semaines")
    }
}
