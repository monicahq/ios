// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import SwiftData

/// A page of the log or of the emails sent: its rows, and how many there are in all.
struct ListPage<Item: Equatable & Sendable>: Equatable, Sendable {
    let items: [Item]
    let total: Int
}

/// The single source of truth for the account's Logs page: the account log and the emails the
/// instance sent, read through the API and never written. It keeps in the offline copy the first page
/// of Activity, the most recent emails, and the copies of the emails read, at most
/// `emailCopiesKept`. See `specs/019-account-logs/research.md`, R2 and R3.
@MainActor
final class AccountLogsRepository {
    /// Entries asked per page of Activity.
    nonisolated static let activityPageSize = 50
    /// Emails asked per page of the full list.
    nonisolated static let emailsPageSize = 25
    /// Emails the page shows, as the web's.
    nonisolated static let recentEmailCount = 5
    /// Copies of emails read kept offline; past it, the least recently read goes.
    nonisolated static let emailCopiesKept = 20

    private static let activityPart = "activity"
    private static let emailsPart = "emails"

    private let sessionManager: SessionManager
    private let offlineCopy: OfflineCopy
    private let now: () -> Date

    init(sessionManager: SessionManager, offlineCopy: OfflineCopy, now: @escaping () -> Date = Date.init) {
        self.sessionManager = sessionManager
        self.offlineCopy = offlineCopy
        self.now = now
    }

    // MARK: Activity

    /// The first page of Activity as the instance last answered it; nil when none was kept.
    func cachedActivity() -> Cached<KeptActivity>? {
        cached(Self.activityPart)
    }

    /// One page of Activity, newest first. The first page is kept for offline reading.
    func activity(page: Int, pageSize: Int = activityPageSize) async throws(ApiError) -> ListPage<LogEntry> {
        let answer: ApiPage<LogResource> = try await get("/api/v1/logs?page=\(page)&per_page=\(pageSize)")
        let found = ListPage(items: answer.items.map(\.entry), total: answer.total)
        if page == 1 {
            store(KeptActivity(entries: found.items, total: found.total), part: Self.activityPart)
        }
        return found
    }

    // MARK: Emails sent

    /// The most recent emails as the instance last answered them; nil when none were kept.
    func cachedRecentEmails() -> Cached<KeptEmails>? {
        cached(Self.emailsPart)
    }

    /// The most recent emails, as the page shows them, kept for offline reading.
    func recentEmails() async throws(ApiError) -> KeptEmails {
        let found = try await emails(page: 1, pageSize: Self.recentEmailCount)
        let kept = KeptEmails(emails: found.items, total: found.total)
        store(kept, part: Self.emailsPart)
        return kept
    }

    /// One page of every email sent, most recent first. Not kept: offline, the recent ones stand in.
    func emails(page: Int, pageSize: Int = emailsPageSize) async throws(ApiError) -> ListPage<EmailSent> {
        let answer: ApiPage<EmailSentResource> = try await get("/api/v1/emails-sent?page=\(page)&per_page=\(pageSize)")
        return ListPage(items: answer.items.map(\.email), total: answer.total)
    }

    /// An email read before, with its copy, as the instance answered it; nil when none was kept.
    /// Reading it makes it the last one the limit removes.
    func cachedEmail(id: String) -> Cached<EmailSent>? {
        guard let row = row(Self.emailPart(id)) else { return nil }
        row.readAt = now()
        offlineCopy.save()
        return cached(Self.emailPart(id))
    }

    /// One email with its copy, kept for offline reading. An email the instance no longer has
    /// (404) is removed from the copy.
    func email(id: String) async throws(ApiError) -> EmailSent {
        do {
            let answer: ApiDocument<EmailSentResource> = try await get("/api/v1/emails-sent/\(id)")
            store(answer.data.email, part: Self.emailPart(id), serverID: id)
            removeOldestEmailCopies()
            return answer.data.email
        } catch .notFound {
            remove(Self.emailPart(id))
            throw .notFound
        }
    }

    // MARK: Private

    private static func emailPart(_ id: String) -> String {
        "email:\(id)"
    }

    private func get<Value: Decodable>(_ path: String) async throws(ApiError) -> Value {
        let response: MonicaClient.Response
        do {
            response = try await sessionManager.authorized("GET", path)
        } catch {
            throw .failed(error)
        }
        return try response.decoded()
    }

    private func cached<Value: Codable & Equatable & Sendable>(_ part: String) -> Cached<Value>? {
        guard let row = row(part), let value = try? JSONDecoder().decode(Value.self, from: row.content) else { return nil }
        return Cached(value: value, updatedAt: row.syncedAt)
    }

    /// Writes `value` as `part`, as read from the instance now.
    private func store(_ value: some Encodable, part: String, serverID: String? = nil) {
        guard let context = offlineCopy.context, let data = try? JSONEncoder().encode(value) else { return }
        let date = now()
        if let row = row(part) {
            row.content = data
            row.syncedAt = date
            row.readAt = date
        } else {
            context.insert(CachedAccountPart(part: part, serverID: serverID, content: data, syncedAt: date))
        }
        offlineCopy.save()
    }

    private func remove(_ part: String) {
        guard let row = row(part) else { return }
        offlineCopy.context?.delete(row)
        offlineCopy.save()
    }

    /// Keeps the `emailCopiesKept` copies read last.
    private func removeOldestEmailCopies() {
        guard let context = offlineCopy.context else { return }
        let descriptor = FetchDescriptor<CachedAccountPart>(
            predicate: #Predicate { $0.serverID != nil },
            sortBy: [SortDescriptor(\.readAt, order: .reverse)]
        )
        guard let copies = try? context.fetch(descriptor), copies.count > Self.emailCopiesKept else { return }
        for copy in copies.dropFirst(Self.emailCopiesKept) {
            context.delete(copy)
        }
        offlineCopy.save()
    }

    private func row(_ part: String) -> CachedAccountPart? {
        var descriptor = FetchDescriptor<CachedAccountPart>(predicate: #Predicate { $0.part == part })
        descriptor.fetchLimit = 1
        return try? offlineCopy.context?.fetch(descriptor).first
    }
}
