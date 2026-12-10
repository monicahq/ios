// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

@testable import Monica
import Testing

struct SettingsItemTests {
    @Test func `the menu lists the web's settings, in its order`() {
        #expect(SettingsGroup.all.map(\.id) == ["you", "contacts", "possessions", "account"])
        #expect(SettingsGroup.all.flatMap(\.items).count == 17)
        #expect(SettingsGroup.all.first?.items.first?.id == "profile")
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
