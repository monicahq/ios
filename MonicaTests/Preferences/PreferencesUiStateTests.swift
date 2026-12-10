// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

struct PreferencesUiStateTests {
    /// 2026-12-10 09:05 UTC.
    private let now = Date(timeIntervalSince1970: 1_796_893_500)

    private let english = Language(
        code: "en",
        label: "English",
        region: "United States",
        dateFormat: .monthFirst,
        numberFormat: .commaDot,
        isDefault: true
    )
    private let french = Language(
        code: "fr_FR",
        label: "Français",
        region: "France",
        dateFormat: .dayFirst,
        numberFormat: .spaceComma,
        isDefault: false
    )
    private let lisbon = TimeZoneEntry(timezone: "Europe/Lisbon", city: "Lisbon", country: "Portugal")
    private let troll = TimeZoneEntry(timezone: "Antarctica/Troll", city: "Troll", country: "")

    private func preferences(
        locale: String? = nil, dateFormat: DateFormat? = nil, numberFormat: NumberFormat? = nil,
        readable: Bool? = true, timezone: String = "Europe/Lisbon"
    ) -> AccountPreferences {
        AccountPreferences(
            locale: locale, timeFormat: .twentyFour, dateFormat: dateFormat, numberFormat: numberFormat,
            usesReadableAddresses: readable, showsVaultList: true, timezone: timezone
        )
    }

    private func state(_ preferences: AccountPreferences? = nil) -> PreferencesUiState {
        var state = PreferencesUiState(preferences: preferences ?? self.preferences())
        state.languages = [english, french]
        state.zones = [lisbon, troll]
        return state
    }

    // MARK: The language

    @Test func `the language chosen is the current one`() {
        #expect(state(preferences(locale: "fr_FR")).currentLanguage == french)
    }

    @Test func `without a choice the language the request was answered in is current`() {
        #expect(state().currentLanguage == english)
    }

    @Test func `before the list arrives the description kept stands in`() {
        var kept = preferences(locale: "fr_FR")
        kept.language = french

        #expect(PreferencesUiState(preferences: kept).currentLanguage == french)
    }

    @Test func `a description kept for another language does not`() {
        var kept = preferences(locale: "de_DE")
        kept.language = french
        let state = PreferencesUiState(preferences: kept)

        #expect(state.currentLanguage == nil)
        #expect(state.value(of: .language, now: now) == "Deutsch (Deutschland)")
    }

    @Test func `without any list, the language the app announces is named`() {
        var state = PreferencesUiState(preferences: preferences())
        state.requestLanguage = "fr"

        #expect(state.value(of: .language, now: now) == "Français")
        #expect(state.languageCode == "fr")
        #expect(state.preview(at: now).hasSuffix("in Français."))
    }

    @Test func `a code the phone cannot name shows as it is`() {
        let state = PreferencesUiState(preferences: preferences(locale: "zz_ZZ"))

        #expect(state.languageLabel == "zz_ZZ")
    }

    // MARK: The values shown

    @Test func `each row shows its value`() {
        let state = state(preferences(locale: "fr_FR", dateFormat: .yearFirst, readable: false))

        #expect(state.value(of: .language, now: now) == "Français")
        #expect(state.value(of: .timeFormat, now: now) == "24-hour")
        #expect(state.value(of: .dateFormat, now: now) == "Year first · 2026-12-21")
        #expect(state.value(of: .numberFormat, now: now) == "Follow the language · 1\u{00A0}234,56")
        #expect(state.value(of: .links, now: now) == "Identifiers")
    }

    @Test func `the preview reads the current preferences`() {
        #expect(state().preview(at: now) == "It is 09:05 on 12/10/2026 where you are, in English.")
    }

    @Test func `the zone's place and sentence`() {
        #expect(state().place == "Lisbon, Portugal")
        #expect(state().timezoneSentence == "Set to Lisbon, Portugal. Dates and reminders are written in Europe/Lisbon.")
        #expect(state().currentClock(at: now) == "+00:00 · 09:05 now")
    }

    @Test func `a zone in no country, or not listed, has the fallback sentence`() {
        let inNoCountry = state(preferences(timezone: "Antarctica/Troll"))
        let notListed = state(preferences(timezone: "Asia/Tokyo"))

        #expect(inNoCountry.place == nil)
        #expect(notListed.place == nil)
        #expect(notListed.timezoneSentence == "Set to Asia/Tokyo. Dates and reminders are written in it.")
    }

    @Test func `the zone kept describes it offline`() {
        var kept = preferences()
        kept.zone = lisbon

        #expect(PreferencesUiState(preferences: kept).place == "Lisbon, Portugal")
    }

    // MARK: The options

    @Test func `the languages are listed with their region, the current one selected`() {
        let options = state(preferences(locale: "fr_FR")).options(for: .language, now: now)

        #expect(options.map(\.label) == ["English", "Français"])
        #expect(options.map(\.detail) == ["United States", "France"])
        #expect(options.map(\.isSelected) == [false, true])
        #expect(options[1].change == .locale("fr_FR"))
        #expect(options[1].speechLanguage == "fr-FR")
    }

    @Test func `the date formats start with following the language`() {
        let options = state().options(for: .dateFormat, now: now)

        #expect(options.map(\.detail) == ["12/21/2026", "21/12/2026", "12/21/2026", "2026-12-21", "21 December 2026"])
        #expect(options.first?.label == "Follow the language")
        #expect(options.first?.isSelected == true)
        #expect(options.first?.change == .dateFormat(nil))
    }

    @Test func `the number formats mark the one chosen`() {
        let options = state(preferences(numberFormat: .dotComma)).options(for: .numberFormat, now: now)

        #expect(options.map(\.isSelected) == [false, false, true, false, false])
        #expect(options.first?.detail == "1,234.56")
    }

    @Test func `the time formats and the links show their examples`() {
        #expect(state().options(for: .timeFormat, now: now).map(\.detail) == ["14:00", "2:00 PM"])
        let links = state().options(for: .links, now: now)
        #expect(links.map(\.isSelected) == [true, false])
        #expect(links.map(\.change) == [.readableAddresses(true), .readableAddresses(false)])
    }

    // MARK: What can be done

    @Test func `online and current, everything can be changed`() {
        let state = state()

        #expect(state.canChangeFormats && state.canChangeVaultList && state.canSearch && state.canUseDevice)
        #expect(state.formatsBlock == nil)
    }

    @Test func `an older instance keeps only the list of vaults and the device's zone`() {
        let state = state(preferences(readable: nil))

        #expect(!state.canChangeFormats && !state.canSearch)
        #expect(state.canChangeVaultList && state.canUseDevice)
        #expect(state.formatsBlock == .outdated)
        #expect(state.onlineBlock == nil)
    }

    @Test func `a missing list means an older instance too`() {
        var state = state()
        state.listsMissing = true

        #expect(state.formatsBlock == .outdated)
    }

    @Test func `offline, nothing can be changed`() {
        var state = state()
        state.staleSince = now

        #expect(!state.canChangeFormats && !state.canChangeVaultList && !state.canSearch && !state.canUseDevice)
        #expect(state.formatsBlock == .offline)
        #expect(state.onlineBlock == .offline)
    }

    @Test func `while a group sends, nothing else is sent`() {
        var state = state()
        state.running = .vaultList

        #expect(!state.canChangeFormats && !state.canChangeVaultList && !state.canSearch && !state.canUseDevice)
    }

    @Test func `without the zones the search cannot be used, and says why`() {
        var state = state()
        state.zones = []

        #expect(!state.canSearch)
        #expect(state.searchBlock == .listMissing)
        #expect(state.canUseDevice)
    }

    @Test func `without the languages only the language cannot be opened`() {
        var state = state()
        state.languages = []

        #expect(!state.canOpen(.language))
        #expect(state.block(of: .language) == .listMissing)
        #expect(state.canOpen(.dateFormat))
        #expect(state.block(of: .dateFormat) == nil)
    }

    @Test func `offline, every row says the connection is needed`() {
        var state = state()
        state.staleSince = now

        #expect(PreferenceSheet.allCases.allSatisfy { state.block(of: $0) == .offline && !state.canOpen($0) })
        #expect(state.searchBlock == .offline)
    }

    // MARK: The search

    @Test func `the results follow the query`() {
        var state = state()
        #expect(state.results.isEmpty && !state.noResults)

        state.query = "lis"
        #expect(state.results == [lisbon])

        state.query = "atlantis"
        #expect(state.results.isEmpty && state.noResults)
    }

    // MARK: Messages

    @Test func `a notice and a failure show under their group only`() {
        var state = state()
        state.notice = .vaultListHidden
        state.failure = .init(section: .timezone, failure: .offline)

        #expect(state.notice(of: .vaultList) == .vaultListHidden)
        #expect(state.notice(of: .formats) == nil)
        #expect(state.failure(of: .timezone) == .offline)
        #expect(state.failure(of: .vaultList) == nil)
        #expect(PreferencesNotice.preferencesSaved.text == "Your preferences are saved. They follow you to every device you sign in from.")
    }
}
