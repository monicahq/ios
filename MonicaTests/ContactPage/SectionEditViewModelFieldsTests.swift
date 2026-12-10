// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// The sheet editing a section, for dates and reminders, rows, files, countries and relations. See
/// `specs/016-contact-section-edit/data-model.md`, "Screen state".
@MainActor
struct SectionEditViewModelFieldsTests {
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

    // MARK: Dates and reminders

    @Test func `a birthday without its year and a reminder at another time go in one save`() async throws {
        let viewModel = try await harness.editingSection("s-dates")
        let birthday = FieldPath(fieldID: "f-birthday")
        guard case var .date(date) = viewModel.state.draft.editable(at: birthday)?.value else {
            Issue.record("Expected a date")
            return
        }
        date.reminder?.isOn = true
        date.reminder?.time = "08:30"
        viewModel.set(.date(date), at: birthday)

        _ = try #require(await viewModel.save())

        let sent = body(saves().first)
        #expect(sent.contains(#""reminders":{"f-birthday":{"#))
        #expect(sent.contains(#""time":"08:30""#))
        #expect(!sent.contains(#""fields""#))
    }

    // MARK: Rows

    @Test func `a row added, then removed, is said removed`() async throws {
        let viewModel = try await harness.editingSection("s-more")
        let agents = FieldPath(fieldID: "f-agents")

        viewModel.addRow(to: "f-agents")

        guard case let .rows(rows) = viewModel.state.draft.editable(at: agents)?.value else {
            Issue.record("Expected rows")
            return
        }
        #expect(rows.count == 2)

        viewModel.removeRow(0, from: "f-agents")

        #expect(viewModel.state.announcement == .rowRemoved(label: "Agents", number: 1))
        viewModel.announced()
        #expect(viewModel.state.announcement == nil)
    }

    @Test func `a refusal on a row's sub-field lands on it`() async throws {
        let viewModel = try await harness.editingSection("s-more")
        viewModel.addRow(to: "f-agents")
        guard case let .rows(rows) = viewModel.state.draft.editable(at: FieldPath(fieldID: "f-agents"))?.value,
              let childID = rows.last?.items.compactMap(\.editable).first?.id
        else {
            Issue.record("Expected a row with a field")
            return
        }
        let child = FieldPath(fieldID: "f-agents", row: 1, childID: childID)
        viewModel.set(.text("Gary"), at: child)
        harness.monica.settings.override = { request in
            guard request.url.path().contains("/sections/") else { return nil }
            return .json(422, """
            {"message":"Invalid.","errors":{"fields.f-agents.1.values.\(childID)":["The name is too long."]}}
            """)
        }

        #expect(await viewModel.save() == nil)

        #expect(viewModel.state.problems[child] == .instance("The name is too long."))
        #expect(viewModel.state.focus == child)
        #expect(viewModel.state.failure == nil)

        viewModel.set(.text("Gar"), at: child)

        #expect(viewModel.state.problems[child] == nil)
    }

    // MARK: Files

    @Test func `a file picked is checked at once against what the field takes`() async throws {
        let viewModel = try await harness.editingSection("s-more")
        let headshot = FieldPath(fieldID: "f-headshot")

        viewModel.pick(PickedFile(name: "me.png", mimeType: "image/png", data: Data("png".utf8)), at: headshot)

        #expect(viewModel.state.problems[headshot] == .fileKindRefused)
        #expect(viewModel.state.announcement == .fileProblem(.fileKindRefused))
        #expect(viewModel.state.refusals == 0)

        viewModel.pick(PickedFile(name: "me.pdf", mimeType: "application/pdf", data: Data("pdf".utf8)), at: headshot)

        #expect(viewModel.state.problems[headshot] == nil)
    }

    @Test func `a file that cannot be read says so under the field`() async throws {
        let viewModel = try await harness.editingSection("s-more")
        let headshot = FieldPath(fieldID: "f-headshot")

        viewModel.pickFailed(at: headshot)

        #expect(viewModel.state.problems[headshot] == .fileUnreadable)
        #expect(viewModel.state.announcement == .fileProblem(.fileUnreadable))
    }

    @Test func `a file picked goes as a multipart save`() async throws {
        let viewModel = try await harness.editingSection("s-more")
        let headshot = FieldPath(fieldID: "f-headshot")
        viewModel.pick(PickedFile(name: "me.pdf", mimeType: "application/pdf", data: Data("%PDF".utf8)), at: headshot)

        _ = try #require(await viewModel.save())

        #expect(saves().first?.method == "POST")
        #expect(body(saves().first).contains(#"filename="me.pdf""#))
    }

    @Test func `a file removed, then a picked one removed, leaves the field empty`() async throws {
        let viewModel = try await harness.editingSection("s-more")
        let headshot = FieldPath(fieldID: "f-headshot")
        viewModel.pick(PickedFile(name: "me.pdf", mimeType: "application/pdf", data: Data()), at: headshot)

        viewModel.removeFile(at: headshot)

        guard case let .file(file) = viewModel.state.draft.editable(at: headshot)?.value else {
            Issue.record("Expected a file")
            return
        }
        #expect(file.picked == nil)
        #expect(file.removed)
        #expect(file.isEmpty)
    }

    // MARK: Countries

    @Test func `the countries are asked once, the first time the list opens`() async throws {
        let viewModel = try await harness.editingSection("s-connect")

        await viewModel.loadCountries()
        await viewModel.loadCountries()

        guard case let .loaded(countries) = viewModel.state.countries else {
            Issue.record("Expected the countries, got \(viewModel.state.countries)")
            return
        }
        #expect(countries.first == Country(code: "US", name: "United States", isFavourite: true))
        #expect(harness.monica.requests.count { $0.url.path().hasSuffix("/countries") } == 1)
    }

    @Test func `the countries offline say so, and are asked again next time`() async throws {
        let viewModel = try await harness.editingSection("s-connect")
        harness.monica.settings.failingContactRoutes = [.countries]

        await viewModel.loadCountries()

        #expect(viewModel.state.countries == .failed(.offline))

        harness.monica.settings.failingContactRoutes = []
        await viewModel.loadCountries()

        guard case .loaded = viewModel.state.countries else {
            Issue.record("Expected the countries")
            return
        }
    }

    // MARK: Relations

    @Test func `a person is searched from two letters, the contact itself left out`() async throws {
        let viewModel = try await harness.editingSection("s-more")
        harness.monica.settings.dashboards["personal"] = FakeMonica.Dashboard(contacts: [
            FakeMonica.Contact(id: "joeytribbiani", name: "Joey Tribbiani"),
            FakeMonica.Contact(id: "chandlerbing", name: "Chandler Bing"),
        ])
        let friend = FieldPath(fieldID: "f-friend")
        viewModel.startSearch(at: friend)

        await viewModel.searchRecords("b")

        #expect(viewModel.state.search?.results.isEmpty == true)
        #expect(harness.monica.requests.allSatisfy { !$0.url.path().hasSuffix("/search") })

        await viewModel.searchRecords("bi")

        #expect(viewModel.state.search?.results.map(\.name) == ["Chandler Bing"])
        #expect(viewModel.state.search?.isSearching == false)
        let request = try #require(harness.monica.requests.last { $0.url.path().hasSuffix("/search") })
        #expect(request.url.query()?.contains("group=people") == true)

        let chandler = try #require(viewModel.state.search?.results.first)
        viewModel.choose(chandler)

        #expect(viewModel.state.search == nil)
        #expect(viewModel.state.draft.editable(at: friend)?.value == .relation(chandler))
    }

    @Test func `a record of one kind is searched in its own group`() async throws {
        let viewModel = try await harness.editingSection("s-more")
        harness.monica.settings.override = { request in
            guard request.url.path().hasSuffix("/search") else { return nil }
            return .json(200, """
            {"data":[{"group":"entity-type-et-org","label":"Organization","total":1,"next_page":null,"results":[\
            {"type":"entity","id":"e-1","name":"Estelle Leonard Talent","vault":{"id":"personal","name":"Personal"},\
            "archived":false,"date":null,"matched":null,"links":{}}]}],"meta":{"query":"est","scope":"vault"}}
            """)
        }
        viewModel.startSearch(at: FieldPath(fieldID: "f-agency"))

        await viewModel.searchRecords("est")

        #expect(viewModel.state.search?.results.map(\.name) == ["Estelle Leonard Talent"])
        #expect(viewModel.state.search?.results.first?.entityType == "Organization")
        let request = try #require(harness.monica.requests.last { $0.url.path().hasSuffix("/search") })
        #expect(request.url.query()?.contains("group=entity-type-et-org") == true)
    }

    @Test func `a search offline says so, and closing it changes nothing`() async throws {
        let viewModel = try await harness.editingSection("s-more")
        harness.monica.settings.searchUnavailable = true
        let friend = FieldPath(fieldID: "f-friend")
        let before = viewModel.state.draft.editable(at: friend)?.value
        viewModel.startSearch(at: friend)

        await viewModel.searchRecords("chandler")

        #expect(viewModel.state.search?.failure != nil)

        viewModel.endSearch()

        #expect(viewModel.state.search == nil)
        #expect(viewModel.state.draft.editable(at: friend)?.value == before)
    }
}
