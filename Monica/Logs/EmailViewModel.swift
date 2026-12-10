// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation

/// One email opened from a list: what the row knew at once, then its copy as readable text, from the
/// offline copy when it was read before. See `specs/019-account-logs/data-model.md`.
@MainActor
@Observable
final class EmailViewModel {
    private(set) var state: EmailUiState
    private let repository: AccountLogsRepository

    init(email: EmailSent, repository: AccountLogsRepository) {
        self.repository = repository
        state = EmailUiState(email: email)
        if let kept = repository.cachedEmail(id: email.id)?.value {
            show(kept)
        }
    }

    /// Reads the email with its copy. Offline, a copy read before stays with the day it was read.
    func load() async {
        if !state.hasCopy {
            state.copy = .loading
        }
        do {
            try await show(repository.email(id: state.email.id))
            state.staleSince = nil
        } catch {
            guard let failure = LogsViewModel.failure(error) else { return }
            if state.hasCopy, error != .notFound {
                state.staleSince = repository.cachedEmail(id: state.email.id)?.updatedAt
            } else {
                state.copy = .failed(failure)
                state.staleSince = nil
            }
        }
    }

    private func show(_ email: EmailSent) {
        state.email = email
        state.copy = email.body.map { .ready(EmailText.plain(fromHTML: $0)) } ?? .notKept
    }
}
