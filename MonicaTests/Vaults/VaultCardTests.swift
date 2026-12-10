// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

struct VaultCardTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let english = Locale(identifier: "en")
    private let french = Locale(identifier: "fr")

    private func vault(
        contactCount: Int = 0,
        isDefault: Bool = false,
        visited age: TimeInterval? = nil,
        faces: [Face]? = [],
        dates: Int? = 0
    ) -> Vault {
        Vault(
            id: "v",
            name: "Personal",
            description: nil,
            colour: .blue,
            isDefault: isDefault,
            contactCount: contactCount,
            lastVisitedAt: age.map { now.addingTimeInterval(-$0) },
            faces: faces,
            upcomingReminderCount: dates
        )
    }

    private func faces(_ count: Int) -> [Face] {
        (1 ... max(count, 1)).prefix(count).map { Face(id: "c\($0)", name: "Person \($0)") }
    }

    // MARK: When it was opened

    @Test func `says when it was opened, relative to now`() {
        let card = VaultCard(vault: vault(visited: 2 * 3600), now: now, locale: english)

        #expect(card.openedLine == "Opened 2 hours ago")
        #expect(!card.showsContactsLine)
    }

    @Test func `says when it was opened, in French`() {
        let card = VaultCard(vault: vault(visited: 3 * 24 * 3600), now: now, locale: french)

        #expect(card.openedLine == "Ouvert il y a 3 jours")
    }

    @Test func `a vault never opened says so`() {
        let card = VaultCard(vault: vault(visited: nil), now: now, locale: english)

        #expect(card.openedLine == "Not opened yet")
    }

    @Test func `a visit in the future is now`() {
        let card = VaultCard(vault: vault(visited: -600), now: now, locale: english)

        #expect(card.openedLine == "Opened now")
    }

    // MARK: Dates this month

    @Test(arguments: [0, 2, 1234])
    func `counts the dates this month`(count: Int) {
        let card = VaultCard(vault: vault(dates: count), now: now, locale: english)

        #expect(card.datesThisMonth == count)
    }

    @Test func `a count the instance does not say is left out`() {
        let card = VaultCard(vault: vault(dates: nil), now: now, locale: english)

        #expect(card.datesThisMonth == nil)
    }

    // MARK: Faces

    @Test func `shows four faces and how many more`() {
        let card = VaultCard(vault: vault(contactCount: 6, faces: faces(4)), now: now, locale: english)

        #expect(card.faces == faces(4))
        #expect(card.moreFaces == 2)
        #expect(!card.isNobodyYet)
    }

    @Test func `no more when every contact has a face`() {
        let card = VaultCard(vault: vault(contactCount: 3, faces: faces(3)), now: now, locale: english)

        #expect(card.faces.count == 3)
        #expect(card.moreFaces == nil)
    }

    @Test func `never more than four faces, whatever the instance sends`() {
        let card = VaultCard(vault: vault(contactCount: 9, faces: faces(6)), now: now, locale: english)

        #expect(card.faces == faces(4))
        #expect(card.moreFaces == 5)
    }

    @Test func `a vault with nobody in it says so`() {
        let card = VaultCard(vault: vault(contactCount: 0, faces: []), now: now, locale: english)

        #expect(card.faces.isEmpty)
        #expect(card.isNobodyYet)
        #expect(card.moreFaces == nil)
    }

    // MARK: An older instance

    @Test func `without faces, the card is the one from before`() {
        let card = VaultCard(vault: vault(contactCount: 6, visited: 3600, faces: nil, dates: 3), now: now, locale: english)

        #expect(card.openedLine == nil)
        #expect(card.showsContactsLine)
        #expect(card.faces.isEmpty)
        #expect(card.moreFaces == nil)
        #expect(!card.isNobodyYet)
        #expect(card.datesThisMonth == nil)
    }

    // MARK: VoiceOver

    @Test func `reads the card in its order`() {
        let card = VaultCard(
            vault: vault(contactCount: 6, isDefault: true, visited: 2 * 3600, faces: faces(4), dates: 2),
            now: now,
            locale: english
        )

        #expect(card.spokenLabel == "Personal, Opened 2 hours ago, Default, 6 contacts, 2 dates this month")
    }

    @Test func `reads the card in French`() {
        let card = VaultCard(vault: vault(contactCount: 1, visited: nil, faces: faces(1), dates: 1), now: now, locale: french)

        #expect(card.spokenLabel == "Personal, Pas encore ouvert, 1 contact, 1 date ce mois-ci")
    }

    @Test func `an empty vault reads no contacts`() {
        let card = VaultCard(vault: vault(contactCount: 0, visited: nil, faces: [], dates: 0), now: now, locale: english)

        #expect(card.spokenLabel == "Personal, Not opened yet, No contacts, 0 dates this month")
    }

    @Test func `leaves out what an older instance does not say`() {
        let card = VaultCard(vault: vault(contactCount: 25, isDefault: true, faces: nil, dates: nil), now: now, locale: english)

        #expect(card.spokenLabel == "Personal, Default, 25 contacts")
    }
}
