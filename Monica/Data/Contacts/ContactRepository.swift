// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import SwiftData

/// The single source of truth for the people of a vault: the instance decides who is listed, in
/// which order and who matches a search; pages of 100 are asked as the person scrolls. Each page
/// answered without a search is kept in the offline copy, one record per contact with its place in
/// each filter's list. See `specs/007-contacts-list/contracts/monica-api.md`, `research.md` (R1,
/// R6, R11) and `data-model.md`, "Refresh rules".
@MainActor
final class ContactRepository {
    /// How many people a page holds: the API's largest page.
    static let pageSize = 100
    /// The longest search the API takes.
    static let longestQuery = 255

    private let sessionManager: SessionManager
    private let offlineCopy: OfflineCopy
    private let now: () -> Date

    init(sessionManager: SessionManager, offlineCopy: OfflineCopy, now: @escaping () -> Date = Date.init) {
        self.sessionManager = sessionManager
        self.offlineCopy = offlineCopy
        self.now = now
    }

    /// The instance address, under which contacts' photos are asked; nil while signed out.
    var instanceBase: String? {
        sessionManager.session?.instance
    }

    // MARK: The instance

    /// One page of a vault's people for `filter`, narrowed by `query` when it is not empty, as the
    /// instance answers it now.
    func page(vaultID: String, filter: ContactFilter, query: String = "", page: Int) async throws(ApiError) -> ContactPage {
        let vault = vaultID.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? vaultID
        var components = URLComponents()
        components.queryItems = [
            URLQueryItem(name: "filter", value: filter.apiValue),
            URLQueryItem(name: "sort", value: "name"),
            URLQueryItem(name: "per_page", value: String(Self.pageSize)),
            URLQueryItem(name: "page", value: String(page)),
        ]
        let query = String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.longestQuery))
        if !query.isEmpty {
            components.queryItems?.append(URLQueryItem(name: "query", value: query))
        }
        // `+` means a space to many servers: send it encoded.
        let queryString = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B") ?? ""
        let answer: ApiPage<ContactResource> = try await get("/api/v1/vaults/\(vault)/contacts?\(queryString)")
        let contacts = ContactPage(rows: answer.items.map(\.row), total: answer.total, page: page)
        // A search's answer is not kept: searches are answered by the instance (research.md R6).
        if query.isEmpty {
            keep(contacts, vaultID: vaultID, filter: filter)
        }
        return contacts
    }

    private func get<Value: Decodable>(_ path: String) async throws(ApiError) -> Value {
        let response: MonicaClient.Response
        do {
            response = try await sessionManager.authorized("GET", path)
        } catch {
            throw ApiError(error)
        }
        return try response.decoded()
    }

    // MARK: The offline copy

    /// The people of `filter` as the instance last answered them, in its order, or nil when that
    /// list was never answered.
    func cachedContacts(vaultID: String, filter: ContactFilter) -> Cached<[ContactRow]>? {
        guard let context = offlineCopy.context else { return nil }
        let kind = Self.freshnessKind(vaultID: vaultID, filter: filter)
        var descriptor = FetchDescriptor<Freshness>(predicate: #Predicate { $0.kind == kind })
        descriptor.fetchLimit = 1
        guard let freshness = try? context.fetch(descriptor).first else { return nil }
        let rows = records(vaultID: vaultID)
            .compactMap { record in record.position(in: filter).map { ($0, record.row) } }
            .sorted { $0.0 < $1.0 }
            .map(\.1)
        return Cached(value: rows, updatedAt: freshness.updatedAt)
    }

    /// Every person kept of vault `vaultID`, or of every vault when nil, each once, for the search
    /// offline. Dated by the oldest list it read; nil when no list was ever kept. Writes nothing
    /// (`specs/008-contact-search/research.md`, R4).
    func keptPeople(vaultID: String?) -> Cached<[KeptPerson]>? {
        guard let context = offlineCopy.context else { return nil }
        let prefix = vaultID.map { Self.freshnessKind(vaultID: $0, filter: nil) } ?? "contacts:"
        let lists = ((try? context.fetch(FetchDescriptor<Freshness>())) ?? []).filter { $0.kind.hasPrefix(prefix) }
        guard let oldest = lists.map(\.updatedAt).min() else { return nil }
        let records: [CachedContact] = if let vaultID {
            records(vaultID: vaultID)
        } else {
            (try? context.fetch(FetchDescriptor<CachedContact>())) ?? []
        }
        let people = records.map { KeptPerson(vaultID: $0.vaultID, row: $0.row) }
        return Cached(value: people, updatedAt: oldest)
    }

    /// Forgets every person of a vault the instance no longer has, and the pages of them kept.
    func forget(vaultID: String) {
        guard let context = offlineCopy.context else { return }
        for record in records(vaultID: vaultID) {
            context.delete(record)
        }
        let prefix = Self.freshnessKind(vaultID: vaultID, filter: nil)
        for freshness in (try? context.fetch(FetchDescriptor<Freshness>())) ?? [] where freshness.kind.hasPrefix(prefix) {
            context.delete(freshness)
        }
        // The pages of its people opened go with it (`specs/009-contact-view/research.md`, R6).
        let parts = FetchDescriptor<CachedContactPart>(predicate: #Predicate { $0.vaultID == vaultID })
        for part in (try? context.fetch(parts)) ?? [] {
            context.delete(part)
        }
        offlineCopy.save()
    }

    /// Makes the copy of `filter`'s list what the instance just answered: page 1 makes the list
    /// exactly that page; a later page takes its places after. A contact listed by several filters is
    /// one record; a record with a change waiting keeps its values, and is never removed.
    private func keep(_ page: ContactPage, vaultID: String, filter: ContactFilter) {
        guard let context = offlineCopy.context else { return }
        let records = records(vaultID: vaultID)
        let incoming = page.rows.map(\.id)
        let changes = reconcile(existing: records.map { ($0.serverID, $0.syncState) }, incoming: incoming)
        var byID = Dictionary(
            records.compactMap { record in record.serverID.map { ($0, record) } },
            uniquingKeysWith: { first, _ in first }
        )
        let offset = (page.page - 1) * Self.pageSize
        let answered = Set(incoming)
        // The places this page answers for, emptied of whoever held them before.
        for record in records {
            guard let position = record.position(in: filter), let id = record.serverID, !answered.contains(id) else { continue }
            if page.page == 1 || (offset ..< offset + Self.pageSize).contains(position) {
                record.setPosition(nil, in: filter)
            }
        }
        let date = now()
        var seen: Set<String> = []
        for (index, row) in page.rows.enumerated() where seen.insert(row.id).inserted {
            let record: CachedContact
            if let known = byID[row.id] {
                record = known
                if changes.update.contains(row.id) {
                    record.refresh(with: row, at: date)
                }
            } else {
                record = CachedContact(row, vaultID: vaultID, at: date)
                context.insert(record)
                byID[row.id] = record
            }
            record.setPosition(offset + index, in: filter)
        }
        for record in records where record.isInNoList && record.syncState == .synced {
            context.delete(record)
        }
        if page.page == 1 {
            let kind = Self.freshnessKind(vaultID: vaultID, filter: filter)
            var descriptor = FetchDescriptor<Freshness>(predicate: #Predicate { $0.kind == kind })
            descriptor.fetchLimit = 1
            if let freshness = try? context.fetch(descriptor).first {
                freshness.updatedAt = date
            } else {
                context.insert(Freshness(kind: kind, updatedAt: date))
            }
        }
        offlineCopy.save()
    }

    /// Forgets one person of a vault's lists, deleted on the instance; the others keep their place.
    func forget(contactID: String, vaultID: String) {
        guard let context = offlineCopy.context else { return }
        for record in records(vaultID: vaultID) where record.serverID == contactID {
            context.delete(record)
        }
        offlineCopy.save()
    }

    private func records(vaultID: String) -> [CachedContact] {
        (try? offlineCopy.context?.fetch(FetchDescriptor<CachedContact>(predicate: #Predicate { $0.vaultID == vaultID }))) ?? []
    }

    /// `contacts:<vault>:<filter>`, the `Freshness` of one list; without a filter, the start shared by
    /// a vault's lists.
    private static func freshnessKind(vaultID: String, filter: ContactFilter?) -> String {
        "contacts:\(vaultID):" + (filter?.rawValue ?? "")
    }
}
