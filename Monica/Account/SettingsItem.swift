// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// A settings page the app has a screen for, which the menu opens in place of the vaults.
enum SettingsPage: Hashable, Sendable {
    case profile
    case preferences
    case logs
}

/// One line of the settings menu, as the web's settings page lists it
/// (`resources/views/app/settings/index.blade.php`). See `specs/017-settings-menu-profile`.
struct SettingsItem: Identifiable, Sendable {
    let id: String
    let title: LocalizedStringResource
    /// An SF Symbol, decorative.
    let symbol: String
    /// The screen it opens; nil while the app has none yet, and the line is shown as not available.
    let page: SettingsPage?

    var isAvailable: Bool {
        page != nil
    }
}

/// A group of the menu, under its heading.
struct SettingsGroup: Identifiable, Sendable {
    let id: String
    let title: LocalizedStringResource
    let items: [SettingsItem]
}

extension SettingsGroup {
    /// Every group of the menu, in the web's order. A later feature makes an item available by giving
    /// it its page.
    static let all: [SettingsGroup] = [
        SettingsGroup(id: "you", title: "settings_group_you", items: [
            SettingsItem(id: "profile", title: "settings_profile", symbol: "person.crop.circle", page: .profile),
            SettingsItem(id: "security", title: "settings_security", symbol: "lock", page: nil),
            SettingsItem(id: "preferences", title: "settings_preferences", symbol: "gearshape", page: .preferences),
            SettingsItem(id: "notifications", title: "settings_notifications", symbol: "bell", page: nil),
            SettingsItem(id: "logs", title: "settings_logs", symbol: "clock.arrow.circlepath", page: .logs),
            SettingsItem(id: "export", title: "settings_export", symbol: "arrow.up.arrow.down", page: nil),
        ]),
        SettingsGroup(id: "contacts", title: "settings_group_contacts", items: [
            SettingsItem(id: "contactsAndMore", title: "settings_contacts_and_more", symbol: "building.2", page: nil),
            SettingsItem(id: "keepInTouch", title: "settings_keep_in_touch", symbol: "arrow.triangle.2.circlepath", page: nil),
            SettingsItem(id: "templates", title: "settings_templates", symbol: "square.stack", page: nil),
            SettingsItem(id: "valueLists", title: "settings_value_lists", symbol: "list.bullet", page: nil),
            SettingsItem(id: "relationshipTypes", title: "settings_relationship_types", symbol: "person.2", page: nil),
            SettingsItem(id: "lifeEventTypes", title: "settings_life_event_types", symbol: "waveform.path.ecg", page: nil),
        ]),
        SettingsGroup(id: "possessions", title: "settings_group_possessions", items: [
            SettingsItem(id: "locations", title: "settings_locations", symbol: "mappin.and.ellipse", page: nil),
            SettingsItem(id: "possessionTypes", title: "settings_possession_types", symbol: "tag", page: nil),
            SettingsItem(id: "possessionTags", title: "settings_possession_tags", symbol: "number", page: nil),
            SettingsItem(id: "possessionConditions", title: "settings_possession_conditions", symbol: "star", page: nil),
        ]),
        SettingsGroup(id: "account", title: "settings_group_account", items: [
            SettingsItem(id: "billing", title: "settings_billing", symbol: "creditcard", page: nil),
        ]),
    ]
}
