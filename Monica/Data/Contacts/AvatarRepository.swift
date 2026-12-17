// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import SwiftData

/// What a photo is, which sets how many of them the offline copy keeps.
enum PhotoKind: String, Sendable {
    /// A person's face: a contact, somebody linked to one, a face on a vault card, the person's own.
    case face
    /// A picture held by an image field of a contact's page.
    case picture

    /// How many photos of this kind the copy keeps, the latest first, so large pictures never push
    /// faces out.
    var capacity: Int {
        switch self {
        case .face: 200
        case .picture: 30
        }
    }
}

/// Photos, fetched from the instance with the session. Each is kept in memory (an hour, two hundred
/// at most) and in the offline copy (`CachedPhoto`, the latest 200 faces and 30 pictures), which is
/// protected, never backed up and erased with the copy at every session end. A photo already seen
/// therefore shows without a connection and after a restart. See `specs/025-offline-photos`.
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
    private let offlineCopy: OfflineCopy
    private let now: () -> Date
    private var entries: [URL: Entry] = [:]
    /// The addresses kept, oldest first, to forget the oldest when full.
    private var order: [URL] = []
    /// The session the photos kept belong to.
    private var owner: UUID?

    init(sessionManager: SessionManager, offlineCopy: OfflineCopy, now: @escaping () -> Date = Date.init) {
        self.sessionManager = sessionManager
        self.offlineCopy = offlineCopy
        self.now = now
    }

    /// The photo at `address`, an address the instance gave; nil when there is none, when the
    /// instance cannot be reached and none was kept, or when the address is not the instance's. A
    /// photo younger than an hour is not asked again; an older one is, and stays when that fails. One
    /// the instance no longer has is forgotten.
    func avatar(at address: URL, kind: PhotoKind = .face) async -> Data? {
        forgetAnotherSession()
        let stored = storedPhoto(at: address)
        if let entry = entries[address], isFresh(entry.fetchedAt) {
            return entry.data
        }
        if let stored, isFresh(stored.receivedAt) {
            remember(stored.data, at: address, receivedAt: stored.receivedAt)
            return stored.data
        }
        let older = stored?.data ?? entries[address]?.data
        guard let response = try? await sessionManager.authorizedImage(at: address) else { return older }
        // The session may have changed while the photo came: it is not kept for the next one.
        forgetAnotherSession()
        guard owner != nil else { return nil }
        if response.status == 404 {
            forget([address])
            return nil
        }
        guard response.status == 200, response.contentType?.lowercased().hasPrefix("image/") == true else { return older }
        let received = now()
        remember(response.data, at: address, receivedAt: received)
        store(response.data, at: address, kind: kind, receivedAt: received)
        return response.data
    }

    /// The photo at `address` as the phone holds it, of any age, without asking the instance: what a
    /// screen shows from its first frame. Nil when none was kept.
    func cached(at address: URL) -> Data? {
        forgetAnotherSession()
        return entries[address]?.data ?? storedPhoto(at: address)?.data
    }

    /// The photos at `addresses` as the phone holds them, by address; an address with none is absent.
    /// One read of the copy for all of them: what a screen shows from its first frame.
    func cached(at addresses: [URL]) -> [URL: Data] {
        forgetAnotherSession()
        var found: [URL: Data] = [:]
        var missing = Set<URL>()
        for address in addresses {
            if let entry = entries[address] {
                found[address] = entry.data
            } else {
                missing.insert(address)
            }
        }
        guard !missing.isEmpty, let context = offlineCopy.context, let rows = try? context.fetch(FetchDescriptor<CachedPhoto>()) else {
            return found
        }
        for row in rows {
            if let key = row.serverID, let address = URL(string: key), missing.contains(address) {
                found[address] = row.content
            }
        }
        return found
    }

    /// Forgets these photos, in memory and in the copy: the photo at an address was replaced.
    func forget(_ addresses: [URL]) {
        for address in addresses {
            entries[address] = nil
            order.removeAll { $0 == address }
            if let row = photoRow(at: address) {
                offlineCopy.context?.delete(row)
            }
        }
        offlineCopy.save()
    }

    private func isFresh(_ receivedAt: Date) -> Bool {
        now().timeIntervalSince(receivedAt) < Self.lifetime
    }

    private func remember(_ data: Data, at address: URL, receivedAt: Date) {
        order.removeAll { $0 == address }
        order.append(address)
        entries[address] = Entry(data: data, fetchedAt: receivedAt)
        while order.count > Self.capacity {
            entries[order.removeFirst()] = nil
        }
    }

    // MARK: The offline copy

    private func photoRow(at address: URL) -> CachedPhoto? {
        guard let context = offlineCopy.context else { return nil }
        let key = address.absoluteString
        var descriptor = FetchDescriptor<CachedPhoto>(predicate: #Predicate { $0.serverID == key })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    private func storedPhoto(at address: URL) -> (data: Data, receivedAt: Date)? {
        photoRow(at: address).map { ($0.content, $0.syncedAt) }
    }

    /// Keeps the photo in the copy, replacing the one of its address, then drops the oldest of its
    /// kind beyond the kind's capacity. Nothing is kept without an open copy.
    private func store(_ data: Data, at address: URL, kind: PhotoKind, receivedAt: Date) {
        guard let context = offlineCopy.context else { return }
        if let row = photoRow(at: address) {
            row.content = data
            row.syncedAt = receivedAt
            row.kind = kind.rawValue
        } else {
            context.insert(CachedPhoto(address: address.absoluteString, kind: kind.rawValue, content: data, syncedAt: receivedAt))
        }
        offlineCopy.save()
        let name = kind.rawValue
        var descriptor = FetchDescriptor<CachedPhoto>(
            predicate: #Predicate { $0.kind == name },
            sortBy: [SortDescriptor(\.syncedAt, order: .reverse)]
        )
        descriptor.fetchOffset = kind.capacity
        if let surplus = try? context.fetch(descriptor), !surplus.isEmpty {
            for row in surplus {
                context.delete(row)
            }
            offlineCopy.save()
        }
    }

    /// Empties the photos in memory when they belong to another session than the current one, or to
    /// none. The copy's own photos go with the copy.
    private func forgetAnotherSession() {
        let current = sessionManager.session?.copyOwner
        guard current != owner else { return }
        entries = [:]
        order = []
        owner = current
    }
}
