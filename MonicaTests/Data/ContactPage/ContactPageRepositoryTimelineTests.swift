// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import SwiftData
import Testing

/// The whole timeline of a contact, against the fake instance. See
/// `specs/015-contact-timeline/contracts/monica-api.md`.
@MainActor
struct ContactPageRepositoryTimelineTests {
    private let harness = Harness()

    private func signedIn() async throws -> ContactPageRepository {
        harness.monica.settings.vaults = FakeMonica.threeVaults
        var sheets = FakeMonica.sheetsOfTheDesign
        sheets["gunther"] = FakeMonica.longTimeline
        harness.monica.settings.contactSheets = sheets
        try await harness.signIn()
        return harness.contactPageRepository
    }

    private func requests(endingWith route: String) -> [URLComponents] {
        harness.monica.requests
            .filter { $0.url.path().hasSuffix(route) }
            .compactMap { URLComponents(url: $0.url, resolvingAgainstBaseURL: false) }
    }

    private func query(_ components: URLComponents) -> [String: String] {
        Dictionary((components.queryItems ?? []).map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { $1 })
    }

    private func records() throws -> [CachedContactPart] {
        try #require(harness.offlineCopy.context).fetch(FetchDescriptor<CachedContactPart>())
    }

    // MARK: The first load

    @Test func `the first load asks the counts and the first page of both slices`() async throws {
        let repository = try await signedIn()

        let timeline = try await repository.wholeTimeline(vaultID: "personal", contactID: "chandlerbing")

        let slices = try #require(requests(endingWith: "/vaults/personal/life-event-slices").first)
        #expect(query(slices) == ["contact": "chandlerbing"])
        let pages = requests(endingWith: "/vaults/personal/life-events").map(query)
        #expect(Set(pages) == [
            ["contact": "chandlerbing", "slice": "upcoming", "per_page": "30", "page": "1"],
            ["contact": "chandlerbing", "slice": "past", "per_page": "30", "page": "1"],
        ])
        #expect(timeline.counts == TimelineCounts(upcoming: 2, past: 6, years: [2009: 2, 2008: 2, 2006: 2]))
        #expect(timeline.upcoming.map(\.id) == ["u1", "u2"])
        #expect(timeline.past.map(\.id) == ["e1", "e2", "e3", "e4", "e5", "e6"])
        #expect(timeline.next == nil)
        #expect(timeline.upcoming.first?.others == ["Monica Geller"])
    }

    @Test func `the first load of a long timeline leaves the next page to ask`() async throws {
        let repository = try await signedIn()

        let timeline = try await repository.wholeTimeline(vaultID: "personal", contactID: "gunther")

        #expect(timeline.upcoming.isEmpty)
        #expect(timeline.past.count == 30)
        #expect(timeline.counts.years == [2026: 20, 2025: 20, 2024: 20, 2023: 15])
        #expect(timeline.next == TimelinePageRequest(slice: .past, page: 2))
    }

    @Test func `a contact that is gone answers not found`() async throws {
        let repository = try await signedIn()

        await #expect(throws: ApiError.notFound) {
            try await repository.wholeTimeline(vaultID: "personal", contactID: "nobody")
        }
    }

    @Test func `offline, the first load fails with the network error`() async throws {
        let repository = try await signedIn()
        harness.monica.settings.failingContactRoutes = [.lifeEventSlices]

        await #expect(throws: ApiError.failed(.unreachable)) {
            try await repository.wholeTimeline(vaultID: "personal", contactID: "chandlerbing")
        }
    }

    // MARK: Later pages

    @Test func `a later page asks its slice and page, thirty at a time`() async throws {
        let repository = try await signedIn()

        let rows = try await repository.timelinePage(
            TimelinePageRequest(slice: .past, page: 2), vaultID: "personal", contactID: "gunther"
        )

        let request = try #require(requests(endingWith: "/vaults/personal/life-events").last)
        #expect(query(request) == ["contact": "gunther", "slice": "past", "per_page": "30", "page": "2"])
        #expect(rows.events.map(\.id) == (31 ... 60).map { "g\($0)" })
        #expect(rows.total == 75)
    }

    @Test func `the pages of a long timeline come in order to its end`() async throws {
        let repository = try await signedIn()
        var timeline = try await repository.wholeTimeline(vaultID: "personal", contactID: "gunther")

        while let next = timeline.next {
            let rows = try await repository.timelinePage(next, vaultID: "personal", contactID: "gunther")
            timeline = timeline.merging(rows.events, of: next.slice, total: rows.total)
        }

        #expect(timeline.past.map(\.id) == (1 ... 75).map { "g\($0)" })
        #expect(timeline.sections.map(\.count) == [20, 20, 20, 15])
        #expect(requests(endingWith: "/vaults/personal/life-events").count == 4)
    }

    // MARK: The offline copy

    @Test func `the first load is kept, and read back with when it was answered`() async throws {
        let repository = try await signedIn()

        let timeline = try await repository.wholeTimeline(vaultID: "personal", contactID: "chandlerbing")

        let row = try #require(records().first { $0.part == ContactPageRepository.wholeTimelinePart })
        #expect(row.contactID == "chandlerbing" && row.vaultID == "personal")
        let cached = try #require(repository.cachedWholeTimeline(vaultID: "personal", contactID: "chandlerbing"))
        #expect(cached.value == timeline)
        #expect(cached.updatedAt == harness.clock.now)
    }

    @Test func `a later page is not kept`() async throws {
        let repository = try await signedIn()
        let first = try await repository.wholeTimeline(vaultID: "personal", contactID: "gunther")

        _ = try await repository.timelinePage(TimelinePageRequest(slice: .past, page: 2), vaultID: "personal", contactID: "gunther")

        #expect(repository.cachedWholeTimeline(vaultID: "personal", contactID: "gunther")?.value == first)
        #expect(try records().count(where: { $0.part == ContactPageRepository.wholeTimelinePart }) == 1)
    }

    @Test func `nothing kept, or a copy that cannot be read, reads as none`() async throws {
        let repository = try await signedIn()
        #expect(repository.cachedWholeTimeline(vaultID: "personal", contactID: "chandlerbing") == nil)

        _ = try await repository.wholeTimeline(vaultID: "personal", contactID: "chandlerbing")
        try #require(records().first { $0.part == ContactPageRepository.wholeTimelinePart }).content = Data("{}".utf8)

        #expect(repository.cachedWholeTimeline(vaultID: "personal", contactID: "chandlerbing") == nil)
    }

    @Test func `the copy is forgotten with the contact, and the contact's page never reads it`() async throws {
        let repository = try await signedIn()
        _ = try await repository.wholeTimeline(vaultID: "personal", contactID: "chandlerbing")

        #expect(ContactPart.allCases.allSatisfy {
            repository.cachedPart($0, vaultID: "personal", contactID: "chandlerbing") == nil
        })

        repository.forget(vaultID: "personal", contactID: "chandlerbing")

        #expect(repository.cachedWholeTimeline(vaultID: "personal", contactID: "chandlerbing") == nil)
        #expect(try records().isEmpty)
    }

    @Test func `a later page of a contact that is gone answers not found`() async throws {
        let repository = try await signedIn()

        await #expect(throws: ApiError.notFound) {
            try await repository.timelinePage(TimelinePageRequest(slice: .past, page: 2), vaultID: "personal", contactID: "nobody")
        }
    }
}
