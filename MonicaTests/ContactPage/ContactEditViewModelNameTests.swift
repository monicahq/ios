// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// Changing the name from the sheet. See `specs/014-contact-edit/spec.md`, User Story 1.
@MainActor
struct ContactEditViewModelNameTests {
    private let harness = Harness()

    private func nameRequests() -> [FakeMonica.Request] {
        harness.monica.requests.filter { $0.method == "PUT" && $0.url.path.hasSuffix("/name") }
    }

    @Test func `typing changes the draft and clears that field's error`() async throws {
        let viewModel = try await harness.editing()
        viewModel.change(.prefix, to: String(repeating: "x", count: 51))
        _ = await viewModel.saveName()
        #expect(viewModel.state.fieldErrors[.prefix] != nil)

        viewModel.change(.prefix, to: "Dr")

        #expect(viewModel.state.name[.prefix] == "Dr")
        #expect(viewModel.state.fieldErrors[.prefix] == nil)
        #expect(viewModel.state.canSaveName)
    }

    @Test func `saving sends what changed and gives the contact the instance answers`() async throws {
        let viewModel = try await harness.editing()
        viewModel.change(.lastName, to: "Bong")
        viewModel.change(.nickname, to: "Chan")
        viewModel.changeNameOrder(.familyFirst)

        let summary = try #require(await viewModel.saveName())

        #expect(summary.name == "Chandler Bong")
        #expect(summary.nickname == "Chan")
        #expect(summary.nameOrder == .familyFirst)
        let request = try #require(nameRequests().first)
        let body = try #require(JSONSerialization.jsonObject(with: request.body) as? [String: String])
        #expect(body == ["last_name": "Bong", "nickname": "Chan", "name_order": "family_first"])
        #expect(viewModel.state.summary == summary)
        #expect(!viewModel.state.hasUnsavedChanges)
        #expect(viewModel.state.running == nil)
    }

    @Test func `a save under way is not sent twice`() async throws {
        let viewModel = try await harness.editing()
        viewModel.change(.lastName, to: "Bong")

        async let first = viewModel.saveName()
        async let second = viewModel.saveName()
        let results = await [first, second]

        #expect(results.compactMap(\.self).count == 1)
        #expect(nameRequests().count == 1)
    }

    @Test func `nothing changed sends nothing`() async throws {
        let viewModel = try await harness.editing()

        #expect(await viewModel.saveName() == nil)
        #expect(nameRequests().isEmpty)
    }

    @Test func `every part emptied is accepted, as on the web`() async throws {
        let viewModel = try await harness.editing()
        viewModel.change(.firstName, to: "")
        viewModel.change(.lastName, to: "")

        let summary = try #require(await viewModel.saveName())

        #expect(summary.name == "Unnamed contact")
    }

    @Test func `a refusal keeps what was typed and says why under the field`() async throws {
        let viewModel = try await harness.editing()
        let long = String(repeating: "x", count: 51)
        viewModel.change(.prefix, to: long)

        #expect(await viewModel.saveName() == nil)

        #expect(viewModel.state.name[.prefix] == long)
        #expect(viewModel.state.fieldErrors[.prefix] == "The prefix field must not be greater than 50 characters.")
        #expect(viewModel.state.failed == nil)
        #expect(viewModel.state.hasUnsavedChanges)
    }

    @Test func `offline keeps what was typed, and Try again sends it again`() async throws {
        let viewModel = try await harness.editing()
        viewModel.change(.lastName, to: "Bong")
        harness.monica.settings.failingContactRoutes = [.name]

        #expect(await viewModel.saveName() == nil)

        #expect(viewModel.state.failure(of: .saveName) == .offline)
        #expect(viewModel.state.name[.lastName] == "Bong")

        harness.monica.settings.failingContactRoutes = []
        let summary = try #require(await viewModel.tryAgain())

        #expect(summary.lastName == "Bong")
        #expect(viewModel.state.failed == nil)
        #expect(nameRequests().count == 2)
    }

    @Test func `a contact deleted meanwhile says so`() async throws {
        let viewModel = try await harness.editing()
        viewModel.change(.lastName, to: "Bong")
        harness.monica.settings.contactSheets["chandlerbing"] = nil

        #expect(await viewModel.saveName() == nil)

        #expect(viewModel.state.failure(of: .saveName) == .gone)
    }

    @Test func `an ended session says nothing here`() async throws {
        let viewModel = try await harness.editing()
        viewModel.change(.lastName, to: "Bong")
        harness.monica.settings.refusesRenewal = true
        harness.clock.advance(by: 3600)

        #expect(await viewModel.saveName() == nil)

        #expect(viewModel.state.failed == nil)
        #expect(viewModel.state.fieldErrors.isEmpty)
    }
}
