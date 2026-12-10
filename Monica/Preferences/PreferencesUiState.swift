// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// Everything the Preferences page shows. See `specs/018-account-preferences/data-model.md`.
struct PreferencesUiState: Equatable {
    struct Failure: Equatable {
        let section: PreferencesSection
        let failure: EditFailure
    }

    /// The preferences as last known; nil before the first answer when none was kept.
    var preferences: AccountPreferences?
    /// Set when the page shows the copy kept on the phone because the instance cannot be reached.
    var staleSince: Date?
    /// Nothing kept and the instance could not answer.
    var loadError: AuthError?
    var languages: [Language] = []
    var zones: [TimeZoneEntry] = []
    /// A list or the change of the preferences answered 404: an older instance.
    var listsMissing = false
    var sheet: PreferenceSheet?
    var help: PreferenceHelp?
    var query = ""
    var running: PreferencesSection?
    var notice: PreferencesNotice?
    var failure: Failure?
    /// The language the app announces to the instance, which a person who never chose reads the API
    /// in: what stands in when the instance does not list its languages.
    var requestLanguage = Bundle.main.preferredLocalizations.first ?? "en"

    // MARK: What can be done

    var isOnline: Bool {
        staleSince == nil
    }

    var isAvailable: Bool {
        preferences?.isAvailable == true && !listsMissing
    }

    var canChangeFormats: Bool {
        formatsBlock == nil && running == nil && preferences != nil
    }

    var canChangeVaultList: Bool {
        isOnline && running == nil && preferences != nil
    }

    var canSearch: Bool {
        searchBlock == nil && running == nil && !zones.isEmpty
    }

    var canUseDevice: Bool {
        isOnline && running == nil && preferences != nil
    }

    /// Why the language, the formats and the links cannot be changed; nil when they can.
    var formatsBlock: PreferencesBlock? {
        !isOnline ? .offline : !isAvailable ? .outdated : nil
    }

    /// Why the list of vaults and the device's zone cannot be changed; nil when they can.
    var onlineBlock: PreferencesBlock? {
        isOnline ? nil : .offline
    }

    /// Why the time zone search cannot be used; nil when it can.
    var searchBlock: PreferencesBlock? {
        formatsBlock ?? (zones.isEmpty ? .listMissing : nil)
    }

    /// Why a row of the Language and formats group cannot be opened; nil when it can.
    func block(of sheet: PreferenceSheet) -> PreferencesBlock? {
        formatsBlock ?? (sheet == .language && languages.isEmpty ? .listMissing : nil)
    }

    func canOpen(_ sheet: PreferenceSheet) -> Bool {
        canChangeFormats && block(of: sheet) == nil
    }

    func failure(of section: PreferencesSection) -> EditFailure? {
        failure?.section == section ? failure?.failure : nil
    }

    func notice(of section: PreferencesSection) -> PreferencesNotice? {
        notice?.section == section ? notice : nil
    }

    // MARK: The values shown

    /// The language the account reads in: the one chosen, or the one the request was answered in.
    var currentLanguage: Language? {
        guard let preferences else { return nil }
        if !languages.isEmpty {
            let found = preferences.locale.map { code in languages.first { $0.code == code } }
                ?? languages.first(where: \.isDefault)
            if let found {
                return found
            }
        }
        return preferences.language.flatMap { $0.code == preferences.locale || preferences.locale == nil ? $0 : nil }
    }

    /// The current language's name: as the instance lists it, or else as the phone names its code in
    /// that language ("Deutsch (Deutschland)"), or the code itself.
    var languageLabel: String {
        if let label = currentLanguage?.label {
            return label
        }
        let code = languageCode
        let locale = Locale(identifier: code)
        return locale.localizedString(forIdentifier: code).map { $0.capitalized(with: locale) } ?? code
    }

    /// The current language's code, for its name to be read in that language.
    var languageCode: String {
        currentLanguage?.code ?? preferences?.locale ?? requestLanguage
    }

    /// The description of the current zone: from the list, or the one kept.
    var currentZone: TimeZoneEntry? {
        guard let preferences else { return nil }
        return zones.first { $0.timezone == preferences.timezone }
            ?? preferences.zone.flatMap { $0.timezone == preferences.timezone ? $0 : nil }
    }

    /// "Lisbon, Portugal"; nil for a zone in no country or not in the list (the web's fallback).
    var place: String? {
        guard let zone = currentZone, !zone.country.isEmpty else { return nil }
        return zone.name
    }

    /// "Set to :place. Dates and reminders are written in :timezone.", or the fallback without a place.
    var timezoneSentence: String {
        let timezone = preferences?.timezone ?? ""
        if let place {
            return String(format: String(localized: "preferences_time_zone_set_place"), place, timezone)
        }
        return String(format: String(localized: "preferences_time_zone_set"), timezone)
    }

    /// The value a row of the Language and formats group shows.
    func value(of sheet: PreferenceSheet, now: Date) -> String {
        guard let preferences else { return "" }
        switch sheet {
        case .language:
            return languageLabel
        case .timeFormat:
            return Self.label(of: preferences.timeFormat)
        case .dateFormat:
            let format = preferences.dateFormat ?? languageDateFormat
            let name = preferences.dateFormat.map(Self.label(of:)) ?? String(localized: "preferences_follow_language")
            return "\(name) · \(dateExample(format, now: now))"
        case .numberFormat:
            let format = preferences.numberFormat ?? languageNumberFormat
            let name = preferences.numberFormat.map(Self.label(of:)) ?? String(localized: "preferences_follow_language")
            return "\(name) · \(PreferenceFormats.numberExample(format))"
        case .links:
            return Self.linksLabel(preferences.usesReadableAddresses ?? true)
        }
    }

    /// The options of a choice sheet, with their examples and the current one selected.
    func options(for sheet: PreferenceSheet, now: Date) -> [PreferenceOption] {
        guard let preferences else { return [] }
        switch sheet {
        case .language:
            let current = currentLanguage?.code ?? preferences.locale
            return languages.map {
                PreferenceOption(
                    id: $0.code, label: $0.label, detail: $0.region, isSelected: $0.code == current,
                    change: .locale($0.code), speechLanguage: $0.speechLanguage
                )
            }
        case .timeFormat:
            return TimeFormat.allCases.map {
                PreferenceOption(
                    id: $0.rawValue, label: Self.label(of: $0), detail: PreferenceFormats.timeExample($0),
                    isSelected: $0 == preferences.timeFormat, change: .timeFormat($0)
                )
            }
        case .dateFormat:
            return dateOptions(preferences, now: now)
        case .numberFormat:
            return numberOptions(preferences)
        case .links:
            let readable = preferences.usesReadableAddresses ?? true
            return [
                PreferenceOption(
                    id: "1", label: Self.linksLabel(true), detail: "/vaults/famille/contacts/jim-halpert",
                    isSelected: readable, change: .readableAddresses(true)
                ),
                PreferenceOption(
                    id: "0", label: Self.linksLabel(false), detail: "/vaults/9f3c8b1e/contacts/1a7e5c90",
                    isSelected: !readable, change: .readableAddresses(false)
                ),
            ]
        }
    }

    private func dateOptions(_ preferences: AccountPreferences, now: Date) -> [PreferenceOption] {
        let follow = PreferenceOption(
            id: "", label: String(localized: "preferences_follow_language"), detail: dateExample(languageDateFormat, now: now),
            isSelected: preferences.dateFormat == nil, change: .dateFormat(nil)
        )
        return [follow] + DateFormat.allCases.map {
            PreferenceOption(
                id: $0.rawValue, label: Self.label(of: $0), detail: dateExample($0, now: now),
                isSelected: $0 == preferences.dateFormat, change: .dateFormat($0)
            )
        }
    }

    private func numberOptions(_ preferences: AccountPreferences) -> [PreferenceOption] {
        let follow = PreferenceOption(
            id: "", label: String(localized: "preferences_follow_language"),
            detail: PreferenceFormats.numberExample(languageNumberFormat),
            isSelected: preferences.numberFormat == nil, change: .numberFormat(nil)
        )
        return [follow] + NumberFormat.allCases.map {
            PreferenceOption(
                id: $0.rawValue, label: Self.label(of: $0), detail: PreferenceFormats.numberExample($0),
                isSelected: $0 == preferences.numberFormat, change: .numberFormat($0)
            )
        }
    }

    /// "It is 14:05 on 21/12/2026 where you are, in English."
    func preview(at date: Date) -> String {
        guard let preferences else { return "" }
        let parts = PreferenceFormats.preview(preferences, language: currentLanguage, at: date)
        return String(format: String(localized: "preferences_preview"), parts.time, parts.date, languageLabel)
    }

    /// ":offset · :clock now" for the current zone; nil for a zone the phone does not know.
    func currentClock(at date: Date) -> String? {
        guard let preferences else { return nil }
        return Self.clockLine(of: preferences.timezone, format: preferences.timeFormat, at: date)
    }

    // MARK: The time zone search

    var results: [TimeZoneEntry] {
        PreferenceFormats.search(zones, query: query)
    }

    var noResults: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && results.isEmpty
    }

    // MARK: Helpers

    static func clockLine(of zone: String, format: TimeFormat, at date: Date) -> String? {
        guard let offset = PreferenceFormats.offset(of: zone, at: date),
              let clock = PreferenceFormats.clock(of: zone, format: format, at: date)
        else { return nil }
        return String(format: String(localized: "preferences_time_zone_now"), offset, clock)
    }

    private var languageDateFormat: DateFormat {
        currentLanguage?.dateFormat ?? .dayFirst
    }

    private var languageNumberFormat: NumberFormat {
        currentLanguage?.numberFormat ?? .commaDot
    }

    private func dateExample(_ format: DateFormat, now: Date) -> String {
        let zone = preferences.flatMap { TimeZone(identifier: $0.timezone) } ?? .current
        let code = currentLanguage?.code ?? preferences?.locale ?? "en"
        return PreferenceFormats.dateExample(format, language: code, now: now, in: zone)
    }

    static func label(of format: TimeFormat) -> String {
        switch format {
        case .twentyFour: String(localized: "preferences_time_24")
        case .twelve: String(localized: "preferences_time_12")
        }
    }

    static func label(of format: DateFormat) -> String {
        switch format {
        case .dayFirst: String(localized: "preferences_date_day_first")
        case .monthFirst: String(localized: "preferences_date_month_first")
        case .yearFirst: String(localized: "preferences_date_year_first")
        case .monthSpelled: String(localized: "preferences_date_month_spelled")
        }
    }

    static func label(of format: NumberFormat) -> String {
        switch format {
        case .commaDot: String(localized: "preferences_number_comma_dot")
        case .dotComma: String(localized: "preferences_number_dot_comma")
        case .spaceComma: String(localized: "preferences_number_space_comma")
        case .noSeparator: String(localized: "preferences_number_no_separator")
        }
    }

    static func linksLabel(_ readable: Bool) -> String {
        readable ? String(localized: "preferences_links_names") : String(localized: "preferences_links_identifiers")
    }
}
