// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// The records a relation field may point to, asked of the vault search. See
/// `specs/016-contact-section-edit/contracts/monica-api.md`, §4.
@MainActor
struct SearchRepositoryRecordsTests {
    private let harness = Harness()

    private nonisolated static let answer = """
    {"data":[\
    {"group":"people","label":"People","total":1,"next_page":null,"results":[\
    {"type":"contact","id":"chandlerbing","name":"Chandler Bing","vault":{"id":"personal","name":"Personal"},\
    "archived":false,"date":null,"matched":null,"links":{}}]},\
    {"group":"entity-type-et-org","label":"Organization","total":1,"next_page":null,"results":[\
    {"type":"entity","id":"e-1","name":"Central Perk","vault":{"id":"personal","name":"Personal"},\
    "archived":false,"date":null,"matched":null,"links":{}}]},\
    {"group":"life-events","label":"Life events","total":1,"next_page":null,"results":[\
    {"type":"life_event","id":"l-1","name":"Moved in","vault":{"id":"personal","name":"Personal"},\
    "archived":false,"date":null,"matched":null,"links":{}}]}],\
    "meta":{"query":"ce","scope":"vault"}}
    """

    private func search(_ target: RelationTarget) async throws -> (records: [RelatedRecord], query: String) {
        harness.monica.settings.vaults = FakeMonica.threeVaults
        try await harness.signIn()
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/search") ? .json(200, Self.answer) : nil
        }
        let records = try await harness.searchRepository.records(vaultID: "personal", query: " ce ", target: target)
        let request = try #require(harness.monica.requests.last { $0.url.path().hasSuffix("/search") })
        return (records, request.url.query() ?? "")
    }

    @Test func `a contact is searched among the people only`() async throws {
        let (records, query) = try await search(.contact)

        #expect(query.contains("group=people"))
        #expect(query.contains("query=ce"))
        #expect(records == [RelatedRecord(
            kind: .contact, id: "chandlerbing", name: "Chandler Bing", initials: nil, colour: nil, isPartial: false, entityType: nil
        )])
    }

    @Test func `a record of one kind is searched in its kind's group`() async throws {
        let (records, query) = try await search(.entity(typeID: "et-org", typeName: "Organization"))

        #expect(query.contains("group=entity-type-et-org"))
        #expect(records.map(\.name) == ["Central Perk"])
        #expect(records.first?.entityType == "Organization")
    }

    @Test func `a record of any kind keeps only the records' groups`() async throws {
        let (records, query) = try await search(.entity(typeID: nil, typeName: nil))

        #expect(!query.contains("group="))
        #expect(records.map(\.id) == ["e-1"])
    }
}
