// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import SwiftData
import Testing

/// Reading a vault's Knowledge from the instance (research R1, R2).
@MainActor
struct KnowledgeRepositoryTests {
    private let harness: Harness
    private let english = Locale(identifier: "en_US")

    init() {
        harness = Harness()
        harness.monica.settings.vaults = FakeMonica.threeVaults
    }

    private var repository: KnowledgeRepository {
        harness.knowledgeRepository
    }

    @Test func `the folders and notes are asked and joined`() async throws {
        try await harness.signIn()

        let contents = try await repository.contents(vaultID: "personal", locale: english)

        #expect(contents.folders.map(\.name) == ["Home", "Travel", "Health"])
        #expect(contents.folders[0].documents.map(\.title) == ["Books read", "Empty note", "Paint colours"])
        #expect(contents.folders[0].documents[2] == .note(
            id: "paint", title: "Paint colours", editedAt: Date(timeIntervalSince1970: 1_800_000_000 + 3 * 86400)
        ))
        #expect(contents.folders[2].documents.isEmpty)
        let paths = harness.monica.requests.map { $0.url.path() }
        #expect(paths.contains { $0.hasSuffix("/api/v1/vaults/personal/knowledge/folders") })
        #expect(paths.contains { $0.hasSuffix("/api/v1/vaults/personal/knowledge/notes") })
    }

    @Test func `one note is read with its text`() async throws {
        try await harness.signIn()

        let note = try await repository.note(vaultID: "personal", noteID: "lisbon")

        #expect(note.title == "Lisbon")
        #expect(note.folderName == "Travel")
        #expect(note.body == "Pastéis de nata at **Manteigaria**.")
    }

    @Test func `an unknown vault is not found`() async throws {
        try await harness.signIn()

        await #expect(throws: ApiError.notFound) { try await repository.contents(vaultID: "gone") }
    }

    @Test func `a deleted note is not found`() async throws {
        harness.monica.settings.knowledge.deletedNoteIDs = ["paint"]
        try await harness.signIn()

        await #expect(throws: ApiError.notFound) { try await repository.note(vaultID: "personal", noteID: "paint") }
        await #expect(throws: ApiError.notFound) { try await repository.note(vaultID: "personal", noteID: "never") }
    }

    @Test func `a server error fails`() async throws {
        try await harness.signIn()
        harness.monica.settings.override = { request in
            request.url.path().contains("/knowledge/") ? .json(500, #"{"message":"Server Error"}"#) : nil
        }

        await #expect(throws: ApiError.failed(.unexpectedAnswer)) { try await repository.contents(vaultID: "personal") }
    }

    @Test func `nothing is read before a session`() async throws {
        await #expect(throws: ApiError.failed(.sessionEnded)) { try await repository.contents(vaultID: "personal") }
    }

    // MARK: The offline copy

    @Test func `the contents are kept and read back the same`() async throws {
        try await harness.signIn()
        let readAt = harness.clock.now

        let contents = try await repository.contents(vaultID: "personal", locale: english)

        #expect(repository.cachedContents(vaultID: "personal", locale: english) == Cached(value: contents, updatedAt: readAt))
        #expect(repository.cachedContents(vaultID: "work", locale: english) == nil)
    }

    @Test func `nothing is kept before the contents were read whole`() async throws {
        try await harness.signIn()
        _ = try await repository.note(vaultID: "personal", noteID: "paint")

        #expect(repository.cachedContents(vaultID: "personal") == nil)
        #expect(repository.cachedNote(vaultID: "personal", noteID: "paint") != nil)
    }

    @Test func `a note's text is kept, and a list refresh keeps it`() async throws {
        try await harness.signIn()
        _ = try await repository.contents(vaultID: "personal", locale: english)
        let readAt = harness.clock.now
        let note = try await repository.note(vaultID: "personal", noteID: "lisbon")
        harness.clock.advance(by: 3600)

        _ = try await repository.contents(vaultID: "personal", locale: english)

        #expect(repository.cachedNote(vaultID: "personal", noteID: "lisbon") == Cached(value: note, updatedAt: readAt))
        #expect(repository.cachedNote(vaultID: "personal", noteID: "paint") == nil)
    }

    @Test func `a folder and a note gone from the answer leave the copy`() async throws {
        try await harness.signIn()
        _ = try await repository.contents(vaultID: "personal", locale: english)
        _ = try await repository.note(vaultID: "personal", noteID: "lisbon")
        harness.monica.settings.knowledge.folders.removeLast()
        harness.monica.settings.knowledge.notes.removeAll { $0.id == "lisbon" }

        _ = try await repository.contents(vaultID: "personal", locale: english)

        let cached = try #require(repository.cachedContents(vaultID: "personal", locale: english))
        #expect(cached.value.folders.map(\.name) == ["Home", "Travel"])
        #expect(!cached.value.folders[1].documents.contains { $0.id == "lisbon" })
        #expect(repository.cachedNote(vaultID: "personal", noteID: "lisbon") == nil)
    }

    @Test func `a record with a change waiting is left alone`() async throws {
        try await harness.signIn()
        _ = try await repository.contents(vaultID: "personal", locale: english)
        let context = try #require(harness.offlineCopy.context)
        let rows = try context.fetch(FetchDescriptor<CachedKnowledgeNote>(predicate: #Predicate { $0.serverID == "lisbon" }))
        let row = try #require(rows.first)
        row.syncState = .pendingUpdate
        row.title = "Lisboa, written offline"
        harness.monica.settings.knowledge.notes.removeAll { $0.id == "lisbon" }

        _ = try await repository.contents(vaultID: "personal", locale: english)
        _ = try? await repository.note(vaultID: "personal", noteID: "paint")

        let kept = try context.fetch(FetchDescriptor<CachedKnowledgeNote>(predicate: #Predicate { $0.serverID == "lisbon" }))
        #expect(kept.map(\.title) == ["Lisboa, written offline"])
    }

    @Test func `a note deleted on the web leaves the copy`() async throws {
        try await harness.signIn()
        _ = try await repository.note(vaultID: "personal", noteID: "paint")
        harness.monica.settings.knowledge.deletedNoteIDs = ["paint"]

        await #expect(throws: ApiError.notFound) { try await repository.note(vaultID: "personal", noteID: "paint") }

        #expect(repository.cachedNote(vaultID: "personal", noteID: "paint") == nil)
    }

    @Test func `a vault forgotten loses its Knowledge only`() async throws {
        try await harness.signIn()
        _ = try await repository.contents(vaultID: "personal")
        _ = try await repository.contents(vaultID: "work")
        _ = try await repository.note(vaultID: "personal", noteID: "paint")

        repository.forget(vaultID: "personal")

        #expect(repository.cachedContents(vaultID: "personal") == nil)
        #expect(repository.cachedNote(vaultID: "personal", noteID: "paint") == nil)
        #expect(repository.cachedContents(vaultID: "work") != nil)
    }

    @Test func `nothing is left after the session ends`() async throws {
        try await harness.signIn()
        _ = try await repository.contents(vaultID: "personal")
        _ = try await repository.note(vaultID: "personal", noteID: "paint")

        await harness.sessionManager.logOut()

        #expect(repository.cachedContents(vaultID: "personal") == nil)
        #expect(repository.cachedNote(vaultID: "personal", noteID: "paint") == nil)
    }
}
