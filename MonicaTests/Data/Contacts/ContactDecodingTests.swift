// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

struct ContactDecodingTests {
    private func page(_ json: String) throws -> ApiPage<ContactResource> {
        try JSONDecoder().decode(ApiPage<ContactResource>.self, from: Data(json.utf8))
    }

    @Test func `reads a contact of the list with everything a row shows`() throws {
        let answer = try page("""
        {"data":[{"type":"contact","id":"c1","attributes":{"name":"Pam Beesly","nickname":"Pammy",\
        "avatar":{"id":"f1","url":"https://x/f1"},"is_favourite":true,"is_partial":false,"is_me":false,\
        "last_interaction_at":1756166400,"updated_at":1756339200},\
        "columns":[{"source":"email","section":null,"field_key":null,"values":["pam@dundermifflin.com","pam@gmail.com"]},\
        {"source":"last-spoke","section":null,"field_key":null,"values":["3 weeks ago"]}]}],\
        "meta":{"page":2,"per_page":100,"total":152}}
        """)

        #expect(answer.total == 152)
        #expect(answer.page == 2)
        #expect(answer.items.map(\.row) == [ContactRow(
            id: "c1",
            name: "Pam Beesly",
            nickname: "Pammy",
            isFavourite: true,
            isPartial: false,
            isMe: false,
            detail: "pam@dundermifflin.com",
            lastSpoke: Day(year: 2025, month: 8, day: 26),
            hasPhoto: true,
            updatedAt: Date(timeIntervalSince1970: 1_756_339_200)
        )])
    }

    @Test func `a contact missing optional fields reads as not favourite, not partial, never spoken to`() throws {
        let answer = try page("""
        {"data":[{"type":"contact","id":"c2","attributes":{"name":"Gunther"}}],"meta":{"total":1}}
        """)

        let row = try #require(answer.items.first?.row)
        #expect(!row.isFavourite && !row.isPartial && !row.isMe && !row.hasPhoto)
        #expect(row.nickname == nil && row.detail == nil && row.lastSpoke == nil && row.updatedAt == nil)
        #expect(answer.page == 1)
    }

    @Test func `a row that cannot be read is dropped, not the page`() throws {
        let answer = try page("""
        {"data":[{"type":"contact","attributes":{"name":"No id"}},\
        {"type":"contact","id":"c3","attributes":{"name":"Mr. Heckles","is_partial":true}}],"meta":{"total":2}}
        """)

        #expect(answer.items.map(\.row.id) == ["c3"])
        #expect(answer.items.first?.row.isPartial == true)
    }

    @Test func `the dashboard still reads its people from the same answer`() throws {
        let answer = try page("""
        {"data":[{"type":"contact","id":"c1","attributes":{"name":"Nora Bing","avatar":null,"last_consulted_at":1800000000},\
        "columns":[]}],"meta":{"total":1}}
        """)

        #expect(answer.items.map(\.entry) == [
            PersonEntry(id: "c1", name: "Nora Bing", viewedAt: Date(timeIntervalSince1970: 1_800_000_000), hasPhoto: false),
        ])
    }
}
