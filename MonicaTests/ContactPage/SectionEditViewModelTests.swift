// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

extension Harness {
    /// Signed in, Joey on the pages, and the sheet open on one of his sections.
    func editingSection(_ sectionID: String, staleSince: Date? = nil) async throws -> SectionEditViewModel {
        monica.settings.vaults = FakeMonica.threeVaults
        monica.settings.contactSheets = ["joeytribbiani": FakeMonica.joey]
        try await signIn()
        return try SectionEditViewModel(
            vaultID: "personal",
            contactID: "joeytribbiani",
            section: FakeMonica.joeySection(sectionID),
            staleSince: staleSince,
            repository: contactPageRepository,
            search: searchRepository,
            locale: Locale(identifier: "en_US")
        )
    }
}

/// How the sheet editing a section opens, saves, fails and is left. See
/// `specs/016-contact-section-edit/data-model.md`, "Screen state".
@MainActor
struct SectionEditViewModelTests {
    private let harness = Harness()

    private func saves() -> [FakeMonica.Request] {
        harness.monica.requests.filter { $0.url.path().contains("/sections/") }
    }

    private func body(_ request: FakeMonica.Request?) -> String {
        request.flatMap { String(bytes: $0.body, encoding: .utf8) } ?? ""
    }

    private let nickname = FieldPath(fieldID: "f-nickname")
    private let job = FieldPath(fieldID: "f-job")
    private let height = FieldPath(fieldID: "f-height")

    // MARK: Opening and leaving

    @Test func `the sheet opens on the section as the page holds it, nothing to save yet`() async throws {
        let since = Date(timeIntervalSince1970: 1_700_000_000)

        let viewModel = try await harness.editingSection("s-basics", staleSince: since)

        #expect(viewModel.state.draft.sectionID == "s-basics")
        #expect(viewModel.state.draft.editable(at: nickname)?.value == .text("Joe"))
        #expect(viewModel.state.staleSince == since)
        #expect(!viewModel.state.canSave)
        #expect(viewModel.state.problems.isEmpty)
        #expect(viewModel.state.failure == nil)
    }

    @Test func `nothing typed closes at once`() async throws {
        let viewModel = try await harness.editingSection("s-basics")

        #expect(viewModel.cancel())
        #expect(!viewModel.state.isConfirmingDiscard)
    }

    @Test func `something typed asks before it is lost, and Keep Editing keeps it`() async throws {
        let viewModel = try await harness.editingSection("s-basics")
        viewModel.set(.text("Joseph"), at: nickname)

        #expect(!viewModel.cancel())
        #expect(viewModel.state.isConfirmingDiscard)

        viewModel.keepEditing()

        #expect(!viewModel.state.isConfirmingDiscard)
        #expect(viewModel.state.draft.editable(at: nickname)?.value == .text("Joseph"))
    }

    @Test func `a change typed back is no change`() async throws {
        let viewModel = try await harness.editingSection("s-basics")
        viewModel.set(.text("Joseph"), at: nickname)
        viewModel.set(.text("Joe"), at: nickname)

        #expect(!viewModel.state.canSave)
        #expect(viewModel.cancel())
    }

    // MARK: Saving

    @Test func `saving sends only what changed and gives the contact the instance answers`() async throws {
        let viewModel = try await harness.editingSection("s-basics")
        viewModel.set(.text("Joseph"), at: nickname)
        viewModel.set(.number("180"), at: height)
        viewModel.set(.yesNo(false), at: FieldPath(fieldID: "f-actor"))

        let summary = try #require(await viewModel.save())

        #expect(summary.name == "Joey Tribbiani")
        #expect(body(saves().first) == #"{"fields":{"f-actor":false,"f-height":180,"f-nickname":"Joseph"}}"#)
        #expect(!viewModel.state.isSaving)
        #expect(viewModel.state.failure == nil)
    }

    @Test func `each choice control sends the ids it holds`() async throws {
        let viewModel = try await harness.editingSection("s-basics")
        let hobbies = FieldPath(fieldID: "f-hobbies")
        let items = try #require(viewModel.state.draft.editable(at: hobbies)?.field.offer?.items)
        viewModel.set(.choice(2), at: FieldPath(fieldID: "f-gender"))
        viewModel.set(.choice(5), at: FieldPath(fieldID: "f-contract"))
        viewModel.set(.choices(ChoiceSet(ids: [6, 9]).toggling(9, in: items).adding("Fencing", in: items)), at: hobbies)

        _ = try #require(await viewModel.save())

        #expect(body(saves().first) == """
        {"fields":{"f-contract":5,"f-gender":2,"f-hobbies":[6]},"new_choices":{"f-hobbies":["Fencing"]}}
        """)
    }

    @Test func `nothing changed sends nothing`() async throws {
        let viewModel = try await harness.editingSection("s-basics")

        #expect(await viewModel.save() == nil)
        #expect(saves().isEmpty)
    }

    @Test func `a save under way is not sent twice`() async throws {
        let viewModel = try await harness.editingSection("s-basics")
        viewModel.set(.text("Joseph"), at: nickname)

        async let first = viewModel.save()
        async let second = viewModel.save()
        let results = await [first, second]

        #expect(results.compactMap(\.self).count == 1)
        #expect(saves().count == 1)
    }

    @Test func `while saving, the sheet cannot be left`() async throws {
        let viewModel = try await harness.editingSection("s-basics")
        viewModel.set(.text("Joseph"), at: nickname)

        async let saved = viewModel.save()
        await Task.yield()
        let leaving = viewModel.state.isSaving ? viewModel.cancel() : false
        _ = await saved

        #expect(!leaving)
    }

    @Test func `what can be known wrong is said under its field before sending, focus on the first`() async throws {
        let viewModel = try await harness.editingSection("s-basics")
        viewModel.set(.text(""), at: job)
        viewModel.set(.number("400"), at: height)

        #expect(await viewModel.save() == nil)

        #expect(saves().isEmpty)
        #expect(viewModel.state.problems[job] == .required)
        #expect(viewModel.state.problems[height] == .outOfRange(min: 0, max: 300))
        #expect(viewModel.state.focus == job)
    }

    @Test func `typing in a field clears its problem only`() async throws {
        let viewModel = try await harness.editingSection("s-basics")
        viewModel.set(.text(""), at: job)
        viewModel.set(.number("x"), at: height)
        _ = await viewModel.save()

        viewModel.set(.text("Chef"), at: job)

        #expect(viewModel.state.problems[job] == nil)
        #expect(viewModel.state.problems[height] == .notANumber)
    }

    @Test func `a refusal puts each message on its field, and the rest at the top`() async throws {
        let viewModel = try await harness.editingSection("s-basics")
        harness.monica.settings.override = { request in
            guard request.url.path().contains("/sections/") else { return nil }
            return .json(422, """
            {"message":"The given data was invalid.","errors":{"fields.f-nickname":["The nickname is too long."],\
            "fields.f-job":["The job is taken."],"contact":["The contact is locked."]}}
            """)
        }
        viewModel.set(.text("Joseph"), at: nickname)
        viewModel.set(.text("Chef"), at: job)

        #expect(await viewModel.save() == nil)

        #expect(viewModel.state.problems[nickname] == .instance("The nickname is too long."))
        #expect(viewModel.state.problems[job] == .instance("The job is taken."))
        #expect(viewModel.state.failure == .refused("The contact is locked."))
        #expect(viewModel.state.focus == nickname)
        #expect(viewModel.state.draft.editable(at: nickname)?.value == .text("Joseph"))
    }

    @Test func `a refusal naming no field of the sheet is said at the top`() async throws {
        let viewModel = try await harness.editingSection("s-basics")
        harness.monica.settings.override = { request in
            guard request.url.path().contains("/sections/") else { return nil }
            return .json(422, #"{"message":"This section cannot be changed.","errors":{}}"#)
        }
        viewModel.set(.text("Joseph"), at: nickname)

        #expect(await viewModel.save() == nil)

        #expect(viewModel.state.problems.isEmpty)
        #expect(viewModel.state.failure == .refused("This section cannot be changed."))

        viewModel.dismissFailure()

        #expect(viewModel.state.failure == nil)
    }

    @Test func `offline keeps what was typed, and Try again sends it again`() async throws {
        let viewModel = try await harness.editingSection("s-basics")
        viewModel.set(.text("Joseph"), at: nickname)
        harness.monica.settings.failingContactRoutes = [.section]

        #expect(await viewModel.save() == nil)

        #expect(viewModel.state.failure == .offline)
        #expect(viewModel.state.draft.editable(at: nickname)?.value == .text("Joseph"))

        harness.monica.settings.failingContactRoutes = []
        _ = try #require(await viewModel.tryAgain())

        #expect(viewModel.state.failure == nil)
        #expect(saves().count == 2)
    }

    @Test func `a section the template no longer places is gone`() async throws {
        let viewModel = try await harness.editingSection("s-basics")
        harness.monica.settings.override = { request in
            request.url.path().contains("/sections/") ? .json(404, #"{"message":"Not found."}"#) : nil
        }
        viewModel.set(.text("Joseph"), at: nickname)

        #expect(await viewModel.save() == nil)

        #expect(viewModel.state.isGone)
        #expect(viewModel.state.failure == nil)
    }

    @Test func `another failure is said with its own message`() async throws {
        let viewModel = try await harness.editingSection("s-basics")
        harness.monica.settings.override = { request in
            request.url.path().contains("/sections/") ? .json(500, #"{"message":"Server error."}"#) : nil
        }
        viewModel.set(.text("Joseph"), at: nickname)

        #expect(await viewModel.save() == nil)

        guard case .other = viewModel.state.failure else {
            Issue.record("Expected another failure, got \(String(describing: viewModel.state.failure))")
            return
        }
    }

    @Test func `an ended session says nothing here`() async throws {
        let viewModel = try await harness.editingSection("s-basics")
        viewModel.set(.text("Joseph"), at: nickname)
        harness.monica.settings.refusesRenewal = true
        harness.clock.advance(by: 3600)

        #expect(await viewModel.save() == nil)

        #expect(viewModel.state.failure == nil)
        #expect(viewModel.state.problems.isEmpty)
        #expect(!viewModel.state.isGone)
    }

    @Test func `every refused save is counted, even with the same problems as before`() async throws {
        let viewModel = try await harness.editingSection("s-basics")
        viewModel.set(.text(""), at: job)

        _ = await viewModel.save()
        _ = await viewModel.save()

        #expect(viewModel.state.refusals == 2)
        #expect(viewModel.state.focus == job)
    }
}
