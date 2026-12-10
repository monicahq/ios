// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// Contacts' photos, fetched from the instance with the session and kept in memory only: never in
/// the offline copy nor anywhere else on the phone. A photo is kept for an hour, as the instance
/// says it stays valid, and two hundred at most; a new session never sees the photos of the one
/// before. See `specs/005-vaults-list-details/research.md`, R3 and R4.
@MainActor
final class AvatarRepository {
    /// How long a photo is shown without asking again: the instance's `max-age`.
    static let lifetime: TimeInterval = 60 * 60
    static let capacity = 200

    private struct Entry {
        let data: Data
        let fetchedAt: Date
    }

    private let sessionManager: SessionManager
    private let now: () -> Date
    private var entries: [URL: Entry] = [:]
    /// The addresses kept, oldest first, to forget the oldest when full.
    private var order: [URL] = []
    /// The session the photos kept belong to.
    private var owner: UUID?

    init(sessionManager: SessionManager, now: @escaping () -> Date = Date.init) {
        self.sessionManager = sessionManager
        self.now = now
    }

    /// The photo at `address`, an address the instance gave; nil when there is none, when the
    /// instance cannot be reached, or when the address is not the instance's. Nothing but a photo is
    /// kept, so a failure is tried again next time.
    func avatar(at address: URL) async -> Data? {
        forgetAnotherSession()
        if let entry = entries[address], now().timeIntervalSince(entry.fetchedAt) < Self.lifetime {
            return entry.data
        }
        guard let response = try? await sessionManager.authorizedImage(at: address),
              response.status == 200,
              response.contentType?.lowercased().hasPrefix("image/") == true
        else { return nil }
        // The session may have changed while the photo came: it is not kept for the next one.
        forgetAnotherSession()
        guard owner != nil else { return nil }
        keep(response.data, at: address)
        return response.data
    }

    private func keep(_ data: Data, at address: URL) {
        order.removeAll { $0 == address }
        order.append(address)
        entries[address] = Entry(data: data, fetchedAt: now())
        while order.count > Self.capacity {
            entries[order.removeFirst()] = nil
        }
    }

    /// Empties the photos when they belong to another session than the current one, or to none.
    private func forgetAnotherSession() {
        let current = sessionManager.session?.copyOwner
        guard current != owner else { return }
        entries = [:]
        order = []
        owner = current
    }
}
