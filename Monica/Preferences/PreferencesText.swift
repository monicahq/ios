// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

// The choices, groups, messages and reasons of the Preferences page, with what each one says.

/// A choice of the Language and formats group, opened in a sheet.
enum PreferenceSheet: String, Identifiable, CaseIterable, Sendable {
    case language
    case timeFormat
    case dateFormat
    case numberFormat
    case links

    var id: Self {
        self
    }

    var title: String {
        switch self {
        case .language: String(localized: "preferences_language")
        case .timeFormat: String(localized: "preferences_time_format")
        case .dateFormat: String(localized: "preferences_date_format")
        case .numberFormat: String(localized: "preferences_number_format")
        case .links: String(localized: "preferences_links")
        }
    }

    /// The title of the sheet, as the web's menu.
    var sheetTitle: String {
        self == .language ? String(localized: "preferences_language_sheet") : title
    }

    var description: String {
        switch self {
        case .language: String(localized: "preferences_language_description")
        case .timeFormat: String(localized: "preferences_time_format_description")
        case .dateFormat: String(localized: "preferences_date_format_description")
        case .numberFormat: String(localized: "preferences_number_format_description")
        case .links: String(localized: "preferences_links_description")
        }
    }
}

/// A help button's question and answer.
enum PreferenceHelp: Sendable {
    case vaultList
    case timezone

    var title: String {
        switch self {
        case .vaultList: String(localized: "preferences_vault_list_help_title")
        case .timezone: String(localized: "preferences_time_zone_help_title")
        }
    }

    var message: String {
        switch self {
        case .vaultList: String(localized: "preferences_vault_list_help")
        case .timezone: String(localized: "preferences_time_zone_help")
        }
    }
}

/// A group of the page, which sends one change at a time.
enum PreferencesSection: Sendable {
    case formats
    case vaultList
    case timezone
}

/// What the page says once a change is saved, under its group, and announces.
enum PreferencesNotice: Equatable, Sendable {
    case preferencesSaved
    case timezoneSaved
    case vaultListShown
    case vaultListHidden

    var section: PreferencesSection {
        switch self {
        case .preferencesSaved: .formats
        case .timezoneSaved: .timezone
        case .vaultListShown, .vaultListHidden: .vaultList
        }
    }

    var text: String {
        switch self {
        case .preferencesSaved:
            "\(String(localized: "preferences_saved")) \(String(localized: "preferences_saved_detail"))"
        case .timezoneSaved:
            "\(String(localized: "preferences_time_zone_saved")) \(String(localized: "preferences_time_zone_saved_detail"))"
        case .vaultListShown: String(localized: "preferences_vault_list_shown")
        case .vaultListHidden: String(localized: "preferences_vault_list_hidden")
        }
    }
}

/// Why a group cannot be changed now, said under it.
enum PreferencesBlock: Equatable, Sendable {
    /// The page shows the copy: the instance cannot be reached.
    case offline
    /// The instance is older than the preferences API.
    case outdated
    /// The instance did not send the list the choice needs.
    case listMissing

    var text: String {
        switch self {
        case .offline: String(localized: "preferences_offline")
        case .outdated: String(localized: "preferences_update_instance")
        case .listMissing: String(localized: "preferences_list_failed")
        }
    }
}

/// One option of a choice sheet.
struct PreferenceOption: Identifiable, Equatable, Sendable {
    let id: String
    let label: String
    /// The web's example, or the language's region.
    let detail: String?
    let isSelected: Bool
    let change: PreferencesChange
    /// The language the label is read in by VoiceOver, for a language's own name.
    var speechLanguage: String?
}
