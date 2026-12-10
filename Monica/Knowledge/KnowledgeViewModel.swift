// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation

/// The Knowledge screen of one vault: its folders with their notes and lists, the copy at once, then
/// the instance's answer. See `specs/020-knowledge-folders-notes/research.md`, R9.
@MainActor
@Observable
final class KnowledgeViewModel {
    private(set) var state = KnowledgeUiState()
    let id: String
    private let vaults: VaultRepository
    private let knowledge: KnowledgeRepository
    private let locale: Locale

    init(id: String, vaults: VaultRepository, knowledge: KnowledgeRepository, locale: Locale = .current) {
        self.id = id
        self.vaults = vaults
        self.knowledge = knowledge
        self.locale = locale
    }

    /// Shows the vault and the copy kept on the phone, then asks the instance.
    func load() async {
        state.vaults = vaults.cachedVaults()?.value ?? []
        if state.vault.vault == nil, let vault = vaults.cachedVault(id: id)?.value {
            state.vault = .loaded(vault, staleSince: nil)
            if state.vaults.isEmpty {
                state.vaults = [vault]
            }
        }
        if case .loaded = state.contents {
            // Already shown: kept until the instance answers.
        } else if let cached = knowledge.cachedContents(vaultID: id, locale: locale) {
            state.contents = .loaded(cached.value, staleSince: nil)
        } else {
            state.contents = .loading
        }
        await ask()
    }

    /// Pull to refresh: the instance's answer replaces what is shown.
    func refresh() async {
        await ask()
    }

    func tryAgain() async {
        await load()
    }

    /// Asks the instance; on a failure, a copy shown stays, said not up to date.
    private func ask() async {
        do {
            let contents = try await knowledge.contents(vaultID: id, locale: locale)
            state.contents = .loaded(contents, staleSince: nil)
        } catch {
            switch error {
            case .failed(.sessionEnded), .failed(.sessionExpired), .failed(.cancelled):
                break
            case .notFound:
                state.vault = .notFound
                state.contents = .notFound
                knowledge.forget(vaultID: id)
            case let .failed(error):
                show(error)
            case .invalid:
                show(.unexpectedAnswer)
            }
        }
    }

    private func show(_ error: AuthError) {
        if let cached = knowledge.cachedContents(vaultID: id, locale: locale) {
            state.contents = .loaded(cached.value, staleSince: cached.updatedAt)
        } else {
            state.contents = .failed(error)
        }
    }
}
