// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// What a vault's card shows and says, decided here so the card view only draws it. Everything comes
/// from the instance except the "and N more" remainder and the wording of the opened line, which is
/// relative to `now` when the card is drawn, also from the offline copy.
///
/// A vault without `faces` comes from an instance before Monica PR #8062, or from a copy kept before
/// the app read them: the card stays the one from before (name, contacts, default), with no detail
/// it cannot be sure of.
struct VaultCard: Equatable {
    /// The most faces a card shows, as the web (`Vault::FACES_SHOWN`).
    static let facesShown = 4

    /// "Opened 3 days ago" or "Not opened yet"; nil when the instance does not say.
    let openedLine: String?
    /// The number of contacts under the name, as before the details came.
    let showsContactsLine: Bool
    let faces: [Face]
    /// How many contacts the faces leave out ("and 2 more"); nil when none.
    let moreFaces: Int?
    /// "Nobody in it yet" in place of the faces.
    let isNobodyYet: Bool
    /// "Dates this month"; nil when the instance does not say.
    let datesThisMonth: Int?
    /// What VoiceOver reads for the whole card, in the order of the card. Faces are not read one by
    /// one: the number of contacts says the same.
    let spokenLabel: String

    init(vault: Vault, now: Date, locale: Locale) {
        let bundle = localizedBundle(for: locale)
        func text(_ key: String) -> String {
            bundle.localizedString(forKey: key, value: nil, table: nil)
        }
        func text(_ key: String, _ argument: CVarArg) -> String {
            String(format: text(key), locale: locale, argument)
        }

        if let faces = vault.faces {
            openedLine = vault.lastVisitedAt.map { text("vault_opened", relativeTime($0, now: now, locale: locale)) }
                ?? text("vault_not_opened")
            self.faces = Array(faces.prefix(Self.facesShown))
            // As the web (`VaultsViewModel::moreFaces` and the `@forelse` of the card): the remainder
            // counts every contact, and "Nobody in it yet" follows the faces, which skip partial and
            // archived contacts. A vault holding only those says nobody yet, and VoiceOver its count.
            let more = vault.contactCount - Self.facesShown
            moreFaces = more > 0 ? more : nil
            isNobodyYet = faces.isEmpty
            datesThisMonth = vault.upcomingReminderCount
        } else {
            openedLine = nil
            faces = []
            moreFaces = nil
            isNobodyYet = false
            datesThisMonth = nil
        }
        showsContactsLine = vault.faces == nil
        spokenLabel = [
            vault.name,
            openedLine,
            vault.isDefault ? text("vault_default") : nil,
            text("vault_contacts %lld", vault.contactCount),
            datesThisMonth.map { text("vault_dates_this_month_spoken %lld", $0) },
        ].compactMap(\.self).joined(separator: ", ")
    }
}
