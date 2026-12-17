// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation

/// The list of vaults a signed-in person lands on. Shows the copy kept on the phone at once, then
/// loads the list from the instance each time it appears, so a vault created, renamed or deleted
/// elsewhere shows without asking. Offline, the copy stays, said not up to date.
@MainActor
@Observable
final class VaultsViewModel {
    private(set) var state = VaultsUiState()
    private let repository: VaultRepository
    private let avatars: AvatarRepository

    init(repository: VaultRepository, avatars: AvatarRepository) {
        self.repository = repository
        self.avatars = avatars
    }

    /// Loads the list. With nothing shown yet, the copy kept on the phone shows at once, or else
    /// the screen shows that it is loading; afterwards the list stays shown and is only replaced
    /// once the new one arrived. When the instance cannot answer, a list shown stays, said not up
    /// to date; a reload asked while one was shown also says it failed. An ended session says
    /// nothing here: the app goes back to the welcome screen, which explains.
    func load() async {
        let wasShown = if case .loaded = state.content {
            true
        } else {
            false
        }
        var copyDate = state.staleSince
        if !wasShown, let cached = repository.cachedVaults() {
            state.content = .loaded(restoringPhotos(in: cached.value))
            copyDate = cached.updatedAt
        } else if wasShown {
            copyDate = copyDate ?? repository.cachedVaults()?.updatedAt
        }
        if case .loaded = state.content {
            state.isRefreshing = true
        } else {
            state.content = .loading
        }
        defer { state.isRefreshing = false }
        do {
            state.content = try await .loaded(repository.vaults())
            state.avatars.merge(avatars.cached(at: state.faceAddresses)) { current, _ in current }
            state.refreshFailed = false
            state.staleSince = nil
        } catch {
            guard let shown = Self.message(for: error) else { return }
            if case .loaded = state.content {
                state.refreshFailed = wasShown
                state.staleSince = copyDate
            } else {
                state.content = .failed(shown)
            }
        }
    }

    /// Gives back to the faces of a copy the address of the photo the phone holds, and shows that
    /// photo: the copy keeps no address, and a face with no photo kept stays without one, so nothing
    /// is asked for it.
    private func restoringPhotos(in vaults: [Vault]) -> [Vault] {
        guard let base = repository.instanceBase else { return vaults }
        func address(_ face: Face, in vault: Vault) -> URL? {
            URL(string: "\(base)/api/v1/vaults/\(vault.id)/contacts/\(face.id)/avatar")
        }
        let candidates = vaults.flatMap { vault in (vault.faces ?? []).compactMap { address($0, in: vault) } }
        let known = avatars.cached(at: candidates)
        guard !known.isEmpty else { return vaults }
        state.avatars.merge(known) { current, _ in current }
        return vaults.map { vault in
            var restored = vault
            restored.faces = vault.faces?.map { face in
                guard face.avatarURL == nil, let found = address(face, in: vault), known[found] != nil else { return face }
                return Face(id: face.id, name: face.name, avatarURL: found)
            }
            return restored
        }
    }

    /// Loads the photos of the faces shown that are not loaded yet, all at once, each shown as it
    /// arrives. A photo that cannot be loaded leaves the face's initials. Run apart from `load()`,
    /// so a reload does not wait for photos.
    func loadAvatars() async {
        let missing = state.faceAddresses.filter { state.avatars[$0] == nil }
        guard !missing.isEmpty else { return }
        let avatars = avatars
        await withTaskGroup(of: (URL, Data?).self) { group in
            for address in missing {
                group.addTask { await (address, avatars.avatar(at: address)) }
            }
            for await loaded in group {
                if let data = loaded.1 {
                    state.avatars[loaded.0] = data
                }
            }
        }
    }

    func tryAgain() async {
        await load()
    }

    func dismissRefreshMessage() {
        state.refreshFailed = false
    }

    /// What to tell the person, or nil when nothing should be said here.
    private static func message(for error: ApiError) -> AuthError? {
        switch error {
        case .failed(.sessionEnded), .failed(.sessionExpired), .failed(.cancelled): nil
        case let .failed(error): error
        case .notFound, .invalid: .unexpectedAnswer
        }
    }
}
