// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation

/// The Preferences page: the account's language, formats, links, list of vaults and time zone. It
/// shows the copy at once, offline too; each change is sent on its own, saved at once as on the web,
/// and shown once the instance confirms it. The app itself keeps following the phone. See
/// `specs/018-account-preferences/data-model.md` and `research.md`.
@MainActor
@Observable
final class PreferencesViewModel {
    private(set) var state: PreferencesUiState
    private let repository: ProfileRepository
    private let deviceTimeZone: () -> String

    init(repository: ProfileRepository, deviceTimeZone: @escaping () -> String = { TimeZone.current.identifier }) {
        self.repository = repository
        self.deviceTimeZone = deviceTimeZone
        state = PreferencesUiState(preferences: repository.cached()?.value.preferences)
    }

    // MARK: Loading

    /// Reads the preferences from the instance, then the languages and time zones it offers. Offline,
    /// the copy shows with the day it was read.
    func load() async {
        do {
            let profile = try await repository.profile()
            state.preferences = profile.preferences
            state.staleSince = nil
            state.loadError = nil
        } catch {
            loadFailed(error)
            return
        }
        if state.preferences?.isAvailable == true {
            await loadLists()
        }
        remember()
    }

    private func loadFailed(_ error: ApiError) {
        switch error {
        case .failed(.sessionEnded), .failed(.sessionExpired), .failed(.cancelled):
            return
        case let .failed(error) where state.preferences == nil:
            state.loadError = error
        case .failed:
            state.staleSince = repository.cached()?.updatedAt
        case .notFound, .invalid:
            if state.preferences == nil {
                state.loadError = .unexpectedAnswer
            }
        }
    }

    /// The languages and the time zones, side by side. A 404 means an older instance.
    private func loadLists() async {
        let repository = repository
        async let languages = Self.result { () async throws(ApiError) in try await repository.languages() }
        async let zones = Self.result { () async throws(ApiError) in try await repository.timezones() }
        let (foundLanguages, foundZones) = await (languages, zones)
        switch foundLanguages {
        case let .success(found): state.languages = found
        case .failure(.notFound): state.listsMissing = true
        case .failure: break
        }
        switch foundZones {
        case let .success(found): state.zones = found
        case .failure(.notFound): state.listsMissing = true
        case .failure: break
        }
    }

    // MARK: Language and formats

    func openSheet(_ sheet: PreferenceSheet) {
        guard state.canOpen(sheet) else { return }
        state.sheet = sheet
    }

    func closeSheet() {
        state.sheet = nil
    }

    /// Saves the option picked in a sheet, which closes.
    func choose(_ change: PreferencesChange) async {
        state.sheet = nil
        guard state.canChangeFormats else { return }
        start(.formats)
        defer { state.running = nil }
        do {
            try await show(repository.savePreferences(change))
            state.notice = .preferencesSaved
        } catch {
            fail(.formats, error)
        }
    }

    // MARK: The list of vaults

    /// Moves the switch at once, and back if the instance refuses.
    func setVaultList(_ shown: Bool) async {
        guard state.canChangeVaultList, let previous = state.preferences?.showsVaultList, previous != shown else { return }
        start(.vaultList)
        state.preferences?.showsVaultList = shown
        defer { state.running = nil }
        do {
            try await show(repository.saveVaultList(shown: shown))
            state.notice = shown ? .vaultListShown : .vaultListHidden
        } catch {
            state.preferences?.showsVaultList = previous
            fail(.vaultList, error)
        }
    }

    // MARK: The time zone

    func change(query: String) {
        state.query = query
    }

    /// Saves a zone the search found.
    func pick(_ zone: TimeZoneEntry) async {
        guard state.canSearch else { return }
        await saveTimezone(zone.timezone)
    }

    /// Saves the phone's zone.
    func useDevice() async {
        guard state.canUseDevice else { return }
        await saveTimezone(deviceTimeZone())
    }

    private func saveTimezone(_ timezone: String) async {
        start(.timezone)
        state.query = ""
        defer { state.running = nil }
        do {
            try await show(repository.saveTimezone(timezone))
            state.notice = .timezoneSaved
        } catch {
            fail(.timezone, error)
        }
    }

    // MARK: Help and messages

    func openHelp(_ help: PreferenceHelp) {
        state.help = help
    }

    func closeHelp() {
        state.help = nil
    }

    func dismissFailure() {
        state.failure = nil
    }

    // MARK: Private

    private func show(_ profile: Profile) {
        state.preferences = profile.preferences
        state.staleSince = nil
        remember()
    }

    /// Keeps the descriptions of the current language and zone with the copy.
    private func remember() {
        guard state.preferences != nil else { return }
        if let kept = repository.remember(language: state.currentLanguage, zone: state.currentZone) {
            state.preferences = kept
        }
    }

    private func start(_ section: PreferencesSection) {
        state.running = section
        state.failure = nil
        state.notice = nil
    }

    private func fail(_ section: PreferencesSection, _ error: ApiError) {
        let failure: EditFailure
        switch error {
        case .failed(.sessionEnded), .failed(.sessionExpired), .failed(.cancelled):
            // The app leaves for the welcome screen: nothing to say.
            return
        case let .failed(error) where error.isNetwork:
            failure = .offline
        case let .failed(error):
            failure = .other(error)
        case .notFound:
            // An older instance: the group says it needs an update.
            state.listsMissing = true
            return
        case let .invalid(refusal):
            failure = .refused(refusal.fields.values.first ?? refusal.message)
        }
        state.failure = .init(section: section, failure: failure)
    }

    private static func result<Value>(_ work: () async throws(ApiError) -> Value) async -> Result<Value, ApiError> {
        do {
            return try await .success(work())
        } catch {
            return .failure(error)
        }
    }
}
