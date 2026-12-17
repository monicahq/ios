// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation

/// The dashboard of one vault: the vault, then its four sections, each shown from the copy kept on
/// the phone at once, then replaced by the instance's answer on its own. Offline, each copy stays,
/// said not up to date; a section that fails never blanks the others. See
/// `specs/006-vault-dashboard/research.md`, R6 to R8.
@MainActor
@Observable
final class DashboardViewModel {
    private(set) var state = DashboardUiState()
    let id: String
    private let vaults: VaultRepository
    private let dashboard: DashboardRepository
    private let avatars: AvatarRepository

    init(id: String, vaults: VaultRepository, dashboard: DashboardRepository, avatars: AvatarRepository) {
        self.id = id
        self.vaults = vaults
        self.dashboard = dashboard
        self.avatars = avatars
    }

    /// Loads the vault and its sections, all at once.
    func load() async {
        state.vaults = vaults.cachedVaults()?.value ?? []
        state.photoBase = dashboard.instanceBase
        async let vault: Void = loadVault()
        async let sections: Void = loadSections(DashboardSectionKind.allCases)
        _ = await (vault, sections)
        // After every section answered, so none writes its copy back once the vault is gone.
        if state.vault == .notFound {
            dashboard.forget(vaultID: id)
        }
    }

    func tryAgain() async {
        await load()
    }

    /// Loads one section again, after it failed.
    func retry(_ kind: DashboardSectionKind) async {
        await loadSection(kind)
    }

    /// Folds a section, or unfolds it.
    func toggle(_ kind: DashboardSectionKind) {
        if state.folded.contains(kind) {
            state.folded.remove(kind)
        } else {
            state.folded.insert(kind)
        }
    }

    /// Shows at once the photos of the faces shown that the phone already holds.
    private func seedPhotos() {
        let missing = state.faceAddresses.filter { state.avatars[$0] == nil }
        state.avatars.merge(avatars.cached(at: missing)) { current, _ in current }
    }

    /// Loads the photos of the faces shown that are not loaded yet, each shown as it arrives. A
    /// photo that cannot be loaded leaves the face's initials.
    func loadAvatars() async {
        let missing = state.faceAddresses.filter { state.avatars[$0] == nil }
        guard !missing.isEmpty else { return }
        let avatars = avatars
        await withTaskGroup(of: (URL, Data?).self) { group in
            for address in missing {
                group.addTask { await (address, avatars.avatar(at: address)) }
            }
            for await (address, data) in group {
                if let data {
                    state.avatars[address] = data
                }
            }
        }
    }

    // MARK: Loading

    private func loadVault() async {
        let cached = vaults.cachedVault(id: id)
        // A "not up to date" line already shown stays until the instance answers.
        let shownStale = state.vault.staleSince
        state.vault = cached.map { .loaded($0.value, staleSince: shownStale) } ?? .loading
        seedPhotos()
        do {
            let vault = try await vaults.vault(id: id)
            state.vault = .loaded(vault, staleSince: nil)
            seedPhotos()
            if state.vaults.isEmpty {
                state.vaults = [vault]
            }
        } catch {
            switch error {
            case .notFound:
                state.vault = .notFound
            case .failed(.sessionEnded), .failed(.sessionExpired), .failed(.cancelled):
                break
            case let .failed(error):
                state.vault = cached.map { .loaded($0.value, staleSince: $0.updatedAt) } ?? .failed(error)
            case .invalid:
                state.vault = .failed(.unexpectedAnswer)
            }
        }
    }

    private func loadSections(_ kinds: [DashboardSectionKind]) async {
        await withTaskGroup(of: Void.self) { group in
            for kind in kinds {
                group.addTask { await self.loadSection(kind) }
            }
        }
    }

    private func loadSection(_ kind: DashboardSectionKind) async {
        let cached = dashboard.cachedSection(kind, vaultID: id)
        let shownStale = state.sections[kind]?.staleSince
        state.sections[kind] = cached.map { .loaded($0.value, staleSince: shownStale) } ?? .loading
        seedPhotos()
        do {
            state.sections[kind] = try await .loaded(dashboard.section(kind, vaultID: id), staleSince: nil)
            seedPhotos()
        } catch {
            switch error {
            case .failed(.sessionEnded), .failed(.sessionExpired), .failed(.cancelled):
                break
            case .invalid where kind == .recent:
                // An instance before Monica PR #8114 cannot sort by last viewed.
                state.sections[kind] = .unavailable
            case let .failed(error):
                state.sections[kind] = cached.map { .loaded($0.value, staleSince: $0.updatedAt) } ?? .failed(error)
            case .notFound, .invalid:
                state.sections[kind] = cached.map { .loaded($0.value, staleSince: $0.updatedAt) } ?? .failed(.unexpectedAnswer)
            }
        }
    }
}
