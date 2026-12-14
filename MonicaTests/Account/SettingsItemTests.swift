// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

@testable import Monica
import Testing

struct SettingsItemTests {
    @Test func `the menu lists the web's settings, in its order`() {
        #expect(SettingsGroup.all.map(\.id) == ["you", "contacts", "possessions"])
        #expect(SettingsGroup.all.flatMap(\.items).count == 14)
        #expect(SettingsGroup.all.first?.items.first?.id == "profile")
    }

    @Test func `the menu has no Notifications, Export and import or Billing, and no empty group`() {
        let ids = SettingsGroup.all.flatMap(\.items).map(\.id)

        #expect(Set(ids).isDisjoint(with: ["notifications", "export", "billing"]))
        #expect(SettingsGroup.all.allSatisfy { !$0.items.isEmpty })
    }

    @Test func `Profile, Preferences and Logs open a page, the others not yet`() {
        let available = SettingsGroup.all.flatMap(\.items).filter(\.isAvailable)

        #expect(available.map(\.id) == ["profile", "preferences", "logs"])
        #expect(available.map(\.page) == [.profile, .preferences, .logs])
    }

    @Test func `every item has its own id`() {
        let ids = SettingsGroup.all.flatMap(\.items).map(\.id)

        #expect(Set(ids).count == ids.count)
    }
}
