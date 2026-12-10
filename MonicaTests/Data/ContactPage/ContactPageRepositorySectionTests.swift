// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Synchronization
import Testing

/// What saving a section sends to the instance and keeps, and the countries an address offers. See
/// `specs/016-contact-section-edit/contracts/monica-api.md`.
@MainActor
struct ContactPageRepositorySectionTests {
    private let harness = Harness()

    private func signedIn() async throws -> ContactPageRepository {
        harness.monica.settings.vaults = FakeMonica.threeVaults
        harness.monica.settings.contactSheets = ["joeytribbiani": FakeMonica.joey]
        try await harness.signIn()
        return harness.contactPageRepository
    }

    private func changes() -> SectionChanges {
        var changes = SectionChanges()
        changes.fields = ["f-nickname": .string("Joseph"), "f-actor": .null]
        return changes
    }

    private func saves() -> [FakeMonica.Request] {
        harness.monica.requests.filter { $0.url.path().contains("/sections/") }
    }

    @Test func `a section is saved as JSON, and the contact it answers is kept`() async throws {
        let repository = try await signedIn()

        let summary = try await repository.saveSection(changes(), sectionID: "s-basics", vaultID: "personal", contactID: "joeytribbiani")

        #expect(summary.name == "Joey Tribbiani")
        let request = try #require(saves().first)
        #expect(request.method == "PUT")
        #expect(request.url.path().hasSuffix("/api/v1/vaults/personal/contacts/joeytribbiani/sections/s-basics"))
        #expect(String(bytes: request.body, encoding: .utf8) == #"{"fields":{"f-actor":null,"f-nickname":"Joseph"}}"#)
        #expect(repository.cachedPart(.contact, vaultID: "personal", contactID: "joeytribbiani") != nil)
    }

    @Test func `the pages read afterwards hold what was saved`() async throws {
        let repository = try await signedIn()

        _ = try await repository.saveSection(changes(), sectionID: "s-basics", vaultID: "personal", contactID: "joeytribbiani")
        let content = try await repository.part(.pages, vaultID: "personal", contactID: "joeytribbiani")

        guard case let .pages(pages) = content else {
            Issue.record("Expected the pages, got \(content)")
            return
        }
        let fields = pages.pages.first?.sections.first?.fields
        #expect(fields?.first { $0.id == "f-nickname" }?.input?.value == .string("Joseph"))
        #expect(fields?.first { $0.id == "f-actor" }?.input == nil)
    }

    @Test func `a file goes as a multipart POST standing for a PUT`() async throws {
        let repository = try await signedIn()
        var changes = SectionChanges()
        changes.fields = ["f-nickname": .string("Joseph")]
        changes.files = ["f-headshot": PickedFile(name: "new.pdf", mimeType: "application/pdf", data: Data("%PDF".utf8))]

        _ = try await repository.saveSection(changes, sectionID: "s-more", vaultID: "personal", contactID: "joeytribbiani")

        let request = try #require(saves().first)
        #expect(request.method == "POST")
        #expect(request.headers["Content-Type"]?.hasPrefix("multipart/form-data; boundary=") == true)
        let body = String(bytes: request.body, encoding: .utf8) ?? ""
        #expect(body.contains("name=\"_method\"\r\n\r\nPUT\r\n"))
        #expect(body.contains("name=\"fields[f-nickname]\"\r\n\r\nJoseph\r\n"))
        #expect(body.contains("name=\"fields[f-headshot]\"; filename=\"new.pdf\"\r\nContent-Type: application/pdf\r\n\r\n%PDF\r\n"))
    }

    @Test func `an upload refused for an expired access is renewed and sent again once`() async throws {
        let repository = try await signedIn()
        let refusals = Counter()
        harness.monica.settings.override = { request in
            guard request.method == "POST", request.url.path().contains("/sections/"), refusals.next() == 1 else { return nil }
            return .json(401, #"{"message":"Unauthenticated."}"#)
        }
        var changes = SectionChanges()
        changes.removedFiles = ["f-headshot"]

        _ = try await repository.saveSection(changes, sectionID: "s-more", vaultID: "personal", contactID: "joeytribbiani")

        #expect(saves().count == 2)
        #expect(harness.monica.tokenRequestCount == 2)
    }

    @Test func `a refusal comes back with the field it names`() async throws {
        let repository = try await signedIn()
        harness.monica.settings.override = { request in
            guard request.url.path().contains("/sections/") else { return nil }
            return .json(422, #"{"message":"The job field is required.","errors":{"fields.f-job":["The job field is required."]}}"#)
        }

        await #expect(throws: ApiError.invalid(Refusal(
            message: "The job field is required.",
            fields: ["fields.f-job": "The job field is required."]
        ))) {
            try await repository.saveSection(changes(), sectionID: "s-basics", vaultID: "personal", contactID: "joeytribbiani")
        }
    }

    @Test func `a section the template no longer places answers not found`() async throws {
        let repository = try await signedIn()

        await #expect(throws: ApiError.notFound) {
            try await repository.saveSection(changes(), sectionID: "s-gone", vaultID: "personal", contactID: "joeytribbiani")
        }
    }

    @Test func `offline, nothing is written to the copy`() async throws {
        let repository = try await signedIn()
        harness.monica.settings.failingContactRoutes = [.section]

        await #expect(throws: ApiError.failed(.unreachable)) {
            try await repository.saveSection(changes(), sectionID: "s-basics", vaultID: "personal", contactID: "joeytribbiani")
        }
        #expect(repository.cachedPart(.contact, vaultID: "personal", contactID: "joeytribbiani") == nil)
    }

    @Test func `the countries list the favourites first, then every country once`() async throws {
        let repository = try await signedIn()

        let countries = try await repository.countries()

        #expect(countries == [
            Country(code: "US", name: "United States", isFavourite: true),
            Country(code: "FR", name: "France", isFavourite: false),
            Country(code: "GB", name: "United Kingdom", isFavourite: false),
            Country(code: "US", name: "United States", isFavourite: false),
        ])
    }
}

/// Counts calls from any thread.
final class Counter: Sendable {
    private let count = Mutex(0)

    func next() -> Int {
        count.withLock { count in
            count += 1
            return count
        }
    }
}
