// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// The pencil of a section on the contact's page, and what the page reads again once a section is
/// saved. See `specs/016-contact-section-edit/research.md`, R9 and R12.
@MainActor
struct ContactViewModelSectionTests {
    private let harness = Harness()

    private func loaded() async throws -> ContactViewModel {
        harness.monica.settings.vaults = FakeMonica.threeVaults
        harness.monica.settings.contactSheets = ["joeytribbiani": FakeMonica.joey]
        try await harness.signIn()
        let viewModel = ContactViewModel(
            vaultID: "personal",
            contactID: "joeytribbiani",
            repository: harness.contactPageRepository,
            avatars: harness.avatarRepository,
            files: harness.contactFileRepository,
            search: harness.searchRepository
        )
        await viewModel.load()
        return viewModel
    }

    private func reads(_ suffix: String) -> Int {
        harness.monica.requests.count { $0.method == "GET" && $0.url.path().hasSuffix(suffix) }
    }

    @Test func `the pencil opens the section as the pages hold it`() async throws {
        let viewModel = try await loaded()

        let editor = try #require(viewModel.makeSectionEditor("s-basics"))

        #expect(editor.state.draft.sectionID == "s-basics")
        #expect(editor.state.staleSince == nil)
        #expect(editor.vaultID == "personal")
        #expect(editor.contactID == "joeytribbiani")
    }

    @Test func `a copy not up to date opens too, and says since when`() async throws {
        let viewModel = try await loaded()
        harness.monica.settings.failingContactRoutes = [.pages]
        await viewModel.retry(.pages)

        let editor = try #require(viewModel.makeSectionEditor("s-basics"))

        #expect(editor.state.staleSince != nil)
    }

    @Test func `a section unknown or holding nothing to change has no editor`() async throws {
        let viewModel = try await loaded()

        #expect(viewModel.makeSectionEditor("s-nowhere") == nil)
        #expect(viewModel.makeSectionEditor("s-layout") == nil)
    }

    @Test func `a section saved gives the contact, then reads the pages and the reminders again only`() async throws {
        let viewModel = try await loaded()
        let editor = try #require(viewModel.makeSectionEditor("s-basics"))
        editor.set(.text("Joseph"), at: FieldPath(fieldID: "f-nickname"))
        let summary = try #require(await editor.save())
        let pagesBefore = reads("/pages")
        let remindersBefore = reads("/reminders")
        let relationshipsBefore = reads("/relationships")

        await viewModel.sectionSaved(summary)

        #expect(viewModel.state.contact == .loaded(summary, staleSince: nil))
        #expect(reads("/pages") == pagesBefore + 1)
        #expect(reads("/reminders") == remindersBefore + 1)
        #expect(reads("/relationships") == relationshipsBefore)
        let nickname = viewModel.state.pages.value?.pages.first?.sections.first?.fields.first { $0.id == "f-nickname" }
        #expect(nickname?.input?.value == .string("Joseph"))
    }

    @Test func `a section gone reads the whole page again`() async throws {
        let viewModel = try await loaded()
        let relationshipsBefore = reads("/relationships")

        await viewModel.sectionGone()

        #expect(reads("/relationships") == relationshipsBefore + 1)
    }
}
