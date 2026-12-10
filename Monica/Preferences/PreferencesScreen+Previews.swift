// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

// The Preferences page's states, as `PreferencesViewModel` produces them, to check by eye in light,
// dark and at the largest text size.

private enum Sample {
    static let english = Language(
        code: "en", label: "English", region: "United States", dateFormat: .monthFirst, numberFormat: .commaDot, isDefault: true
    )
    static let languages = [
        Language(code: "de_DE", label: "Deutsch", region: "Deutschland", dateFormat: .dayFirst, numberFormat: .dotComma, isDefault: false),
        english,
        Language(code: "fr_FR", label: "Français", region: "France", dateFormat: .dayFirst, numberFormat: .spaceComma, isDefault: false),
    ]
    static let zones = [
        TimeZoneEntry(timezone: "America/Chicago", city: "Chicago", country: "United States"),
        TimeZoneEntry(timezone: "Europe/Lisbon", city: "Lisbon", country: "Portugal"),
        TimeZoneEntry(timezone: "America/Los_Angeles", city: "Los Angeles", country: "United States"),
        TimeZoneEntry(timezone: "America/New_York", city: "New York", country: "United States"),
        TimeZoneEntry(timezone: "Europe/Paris", city: "Paris", country: "France"),
    ]
    static let preferences = AccountPreferences(
        locale: nil, timeFormat: .twentyFour, dateFormat: .yearFirst, numberFormat: nil, usesReadableAddresses: true,
        showsVaultList: true, timezone: "Europe/Paris"
    )
    static let account = AccountBadge(name: "Phoebe Buffay", photo: nil)

    static func state(_ change: (inout PreferencesUiState) -> Void = { _ in }) -> PreferencesUiState {
        var state = PreferencesUiState(preferences: preferences)
        state.languages = languages
        state.zones = zones
        change(&state)
        return state
    }
}

@MainActor
private func screen(_ state: PreferencesUiState) -> some View {
    PreferencesScreen(
        state: state,
        account: Sample.account,
        onAccount: {},
        onOpenSheet: { _ in },
        onCloseSheet: {},
        onChoose: { _ in },
        onSetVaultList: { _ in },
        onQuery: { _ in },
        onPickZone: { _ in },
        onUseDevice: {},
        onOpenHelp: { _ in },
        onCloseHelp: {},
        onDismissFailure: {},
        onRetry: {}
    )
}

#Preview("Loaded") {
    screen(Sample.state())
}

#Preview("Loaded, dark") {
    screen(Sample.state())
        .preferredColorScheme(.dark)
}

#Preview("Older instance") {
    screen(Sample.state {
        $0.preferences?.usesReadableAddresses = nil
        $0.languages = []
        $0.zones = []
    })
}

#Preview("Offline copy") {
    screen(Sample.state { $0.staleSince = Date(timeIntervalSince1970: 1_796_212_800) })
}

#Preview("Offline copy, dark") {
    screen(Sample.state { $0.staleSince = Date(timeIntervalSince1970: 1_796_212_800) })
        .preferredColorScheme(.dark)
}

#Preview("Loading") {
    screen(PreferencesUiState())
}

#Preview("Failed") {
    screen(PreferencesUiState(loadError: .unreachable))
}

#Preview("Sending, then saved") {
    screen(Sample.state {
        $0.running = .vaultList
        $0.notice = .preferencesSaved
    })
}

#Preview("Refused, dark") {
    screen(Sample.state {
        $0.failure = .init(section: .timezone, failure: .refused("That is not a time zone the application knows."))
    })
    .preferredColorScheme(.dark)
}

#Preview("Search with results") {
    screen(Sample.state { $0.query = "united" })
}

#Preview("Search with no result, dark") {
    screen(Sample.state { $0.query = "atlantis" })
        .preferredColorScheme(.dark)
}

#Preview("Help") {
    screen(Sample.state { $0.help = .vaultList })
}

#Preview("Largest text, French") {
    screen(Sample.state())
        .environment(\.locale, Locale(identifier: "fr_FR"))
        .dynamicTypeSize(.accessibility5)
}

// MARK: The choice sheets

@MainActor
private func sheet(_ sheet: PreferenceSheet, _ state: PreferencesUiState = Sample.state()) -> some View {
    PreferencesChoiceSheetView(
        title: sheet.sheetTitle,
        options: state.options(for: sheet, now: .now),
        onChoose: { _ in },
        onCancel: {}
    )
}

#Preview("Sheet: language") {
    sheet(.language)
}

#Preview("Sheet: time format, dark") {
    sheet(.timeFormat)
        .preferredColorScheme(.dark)
}

#Preview("Sheet: date format") {
    sheet(.dateFormat)
}

#Preview("Sheet: number format, dark") {
    sheet(.numberFormat)
        .preferredColorScheme(.dark)
}

#Preview("Sheet: links") {
    sheet(.links)
}

#Preview("Sheet: date format, largest text") {
    sheet(.dateFormat)
        .dynamicTypeSize(.accessibility5)
}

// MARK: Dark and sending variants

#Preview("Older instance, dark") {
    screen(Sample.state {
        $0.preferences?.usesReadableAddresses = nil
        $0.languages = []
        $0.zones = []
    })
    .preferredColorScheme(.dark)
}

#Preview("Formats sending, dark") {
    screen(Sample.state { $0.running = .formats })
        .preferredColorScheme(.dark)
}

#Preview("Search with results, dark") {
    screen(Sample.state { $0.query = "united" })
        .preferredColorScheme(.dark)
}

#Preview("Failed, dark") {
    screen(PreferencesUiState(loadError: .unreachable))
        .preferredColorScheme(.dark)
}

#Preview("Largest text, French, dark") {
    screen(Sample.state())
        .environment(\.locale, Locale(identifier: "fr_FR"))
        .dynamicTypeSize(.accessibility5)
        .preferredColorScheme(.dark)
}

#Preview("Sheet: language, dark") {
    sheet(.language)
        .preferredColorScheme(.dark)
}

#Preview("Sheet: links, dark") {
    sheet(.links)
        .preferredColorScheme(.dark)
}
