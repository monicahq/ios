// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

struct SearchDecodingTests {
    private func page(_ json: String) throws -> SearchPage {
        try JSONDecoder().decode(SearchAnswer.self, from: Data(json.utf8)).page
    }

    @Test func `the people group gives the people found, their total and the next page`() throws {
        let page = try page("""
        {"data":[{"group":"people","label":"People","total":31,"next_page":2,"results":[
          {"type":"contact","id":"dwight","name":"Dwight Schrute","vault":{"id":"work","name":"Dunder Mifflin"},
           "archived":true,"date":null,"matched":{"label":"Employer","excerpt":"Schrute Farms"},"links":{"web":"x"}},
          {"type":"contact","id":"jim","name":"Jim Halpert","vault":{"id":"work","name":"Dunder Mifflin"},
           "archived":false,"date":null,"matched":null}
        ]}],"meta":{"query":"farms","scope":"vault"}}
        """)

        #expect(page == SearchPage(
            people: [
                PersonFound(
                    id: "dwight", name: "Dwight Schrute", vaultID: "work", vaultName: "Dunder Mifflin", isArchived: true,
                    matched: Match(label: "Employer", excerpt: "Schrute Farms")
                ),
                PersonFound(id: "jim", name: "Jim Halpert", vaultID: "work", vaultName: "Dunder Mifflin", isArchived: false, matched: nil),
            ],
            total: 31,
            nextPage: 2
        ))
    }

    @Test func `nobody found is an empty page`() throws {
        #expect(try page(#"{"data":[],"meta":{"query":"zz","scope":"vault"}}"#) == SearchPage(people: [], total: 0, nextPage: nil))
    }

    @Test func `a link or a sensitive value has no text`() throws {
        let page = try page("""
        {"data":[{"group":"people","label":"People","total":1,"next_page":null,"results":[
          {"type":"contact","id":"d","name":"D","vault":{"id":"w","name":"W"},"archived":false,"matched":{"label":"Brother","excerpt":null}}
        ]}]}
        """)

        #expect(page.people.first?.matched == Match(label: "Brother", excerpt: nil))
        #expect(page.nextPage == nil)
    }

    @Test func `other groups and other kinds of record are left out`() throws {
        let page = try page("""
        {"data":[
          {"group":"life-events","label":"Life events","total":1,"next_page":null,"results":[
            {"type":"life_event","id":"e","name":"Trip","vault":{"id":"w","name":"W"}}]},
          {"group":"people","label":"People","total":2,"next_page":null,"results":[
            {"type":"entity","id":"x","name":"X","vault":{"id":"w","name":"W"}},
            {"type":"contact","id":"d","name":"D","vault":{"id":"w","name":"W"}}]}
        ]}
        """)

        #expect(page.people.map(\.id) == ["d"])
        #expect(page.people.first?.isArchived == false)
    }

    @Test func `a result without an id is not an answer the app can read`() {
        #expect(throws: (any Error).self) {
            try page("""
            {"data":[{"group":"people","label":"People","total":1,"next_page":null,"results":[
              {"type":"contact","name":"D","vault":{"id":"w","name":"W"}}]}]}
            """)
        }
    }
}
