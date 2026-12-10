// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

struct DashboardDecodingTests {
    private func page<Item: Decodable>(_: Item.Type, _ json: String) throws -> ApiPage<Item> {
        try JSONDecoder().decode(ApiPage<Item>.self, from: Data(json.utf8))
    }

    // MARK: Days

    @Test func `reads a day written year, month, day`() {
        #expect(Day("2026-10-09") == Day(year: 2026, month: 10, day: 9))
    }

    @Test(arguments: ["2026-13-01", "2026-02-30", "2026-10", "26-10-09", "2026-10-09T12:00", ""])
    func `refuses what is not a day`(text: String) {
        #expect(Day(text) == nil)
    }

    @Test func `counts the days between two days, across months and years`() {
        #expect(Day(year: 2026, month: 12, day: 30).days(to: Day(year: 2027, month: 1, day: 2)) == 3)
        #expect(Day(year: 2026, month: 3, day: 2).days(to: Day(year: 2026, month: 2, day: 27)) == -3)
    }

    @Test func `orders days`() {
        #expect(Day(year: 2025, month: 12, day: 31) < Day(year: 2026, month: 1, day: 1))
        #expect(!(Day(year: 2026, month: 1, day: 1) < Day(year: 2026, month: 1, day: 1)))
    }

    // MARK: Life events

    @Test func `reads a life event and who was there, in order`() throws {
        let answer = try page(LifeEventResource.self, """
        {"data":[{"type":"life_event","id":"e1","attributes":{"name":"Trip to London","happened_on":"2026-11-23",\
        "date_precision":"day","participants":[{"id":"c1","name":"Phoebe Buffay","position":0},\
        {"id":"c2","name":"Richard Burke","position":1}]}}],"meta":{"total":656}}
        """)

        #expect(answer.total == 656)
        #expect(answer.items.compactMap(\.entry) == [TimelineEntry(
            id: "e1", name: "Trip to London", day: Day(year: 2026, month: 11, day: 23), precision: .day,
            participants: ["Phoebe Buffay", "Richard Burke"]
        )])
    }

    @Test func `a precision the app does not know reads as a day, and none as no participant`() throws {
        let answer = try page(LifeEventResource.self, """
        {"data":[{"id":"e1","attributes":{"name":"Moved","happened_on":"2024-03-01","date_precision":"fortnight"}},\
        {"id":"e2","attributes":{"name":"Born","happened_on":"1990-01-01","date_precision":"year","participants":[]}}],\
        "meta":{"total":2}}
        """)

        let entries = answer.items.compactMap(\.entry)
        #expect(entries.map(\.precision) == [.day, .year])
        #expect(entries.map(\.participants) == [[], []])
    }

    @Test func `a life event whose day cannot be read is dropped, the others kept`() throws {
        let answer = try page(LifeEventResource.self, """
        {"data":[{"id":"e1","attributes":{"name":"Lost","happened_on":"soon"}},{"id":"e2","attributes":{"happened_on":"2026-01-01"}},\
        {"id":"e3","attributes":{"name":"Kept","happened_on":"2026-01-02"}}],"meta":{"total":3}}
        """)

        #expect(answer.items.compactMap(\.entry).map(\.id) == ["e3"])
        #expect(answer.total == 3)
    }

    @Test func `a page without its total cannot be read`() {
        #expect(throws: (any Error).self) {
            try page(LifeEventResource.self, #"{"data":[]}"#)
        }
    }

    // MARK: Reminder dates

    private let today = Day(year: 2026, month: 12, day: 2)

    @Test func `reads a reminder date about a contact`() throws {
        let answer = try page(ReminderDateResource.self, """
        {"data":[{"type":"reminder_occurrence","id":"o1","attributes":{"reminder":"r1","name":"Rachel Green's birthday",\
        "date":"2026-12-05","category":"upcoming","subject":{"type":"contact","id":"c1","name":"Rachel Green"}}}],\
        "meta":{"total":3}}
        """)

        #expect(answer.items.compactMap { $0.entry(today: today) } == [AttentionEntry(
            id: "o1", name: "Rachel Green's birthday", subject: .contact(id: "c1", name: "Rachel Green"),
            day: Day(year: 2026, month: 12, day: 5), category: .upcoming
        )])
    }

    @Test func `a date about a group is named without a face, and one without a subject has none`() throws {
        let answer = try page(ReminderDateResource.self, """
        {"data":[{"id":"o1","attributes":{"name":"Book the room","date":"2026-12-02","category":"today",\
        "subject":{"type":"group","id":"g1","name":"Book club"}}},\
        {"id":"o2","attributes":{"name":"Renew","date":"2026-12-03","category":"upcoming"}}],"meta":{"total":2}}
        """)

        #expect(answer.items.compactMap { $0.entry(today: today) }.map(\.subject) == [.other(name: "Book club"), nil])
    }

    @Test func `a date not generated yet takes its reminder and its day as identity`() throws {
        let answer = try page(ReminderDateResource.self, """
        {"data":[{"id":null,"attributes":{"reminder":"r9","name":"Call Joey","date":"2026-12-08","category":"upcoming"}}],\
        "meta":{"total":1}}
        """)

        #expect(answer.items.compactMap { $0.entry(today: today) }.map(\.id) == ["r9@2026-12-08"])
    }

    @Test(arguments: [("2026-11-30", AttentionEntry.Category.overdue), ("2026-12-02", .today), ("2026-12-09", .upcoming)])
    func `a date without a category is placed against today`(date: String, category: AttentionEntry.Category) throws {
        let answer = try page(ReminderDateResource.self, """
        {"data":[{"id":"o1","attributes":{"name":"Call","date":"\(date)","category":null}}],"meta":{"total":1}}
        """)

        #expect(answer.items.compactMap { $0.entry(today: today) }.map(\.category) == [category])
    }

    // MARK: Contacts

    @Test func `reads a contact, whether it has a photo, and when it was viewed`() throws {
        let answer = try page(ContactResource.self, """
        {"data":[{"type":"contact","id":"c1","attributes":{"name":"Nora Bing","avatar":{"id":"f1","url":"https://x/f1"},\
        "last_consulted_at":1800000000,"is_favourite":true}},\
        {"type":"contact","id":"c2","attributes":{"name":"Gunther","avatar":null,"last_consulted_at":null}}],\
        "meta":{"total":12}}
        """)

        #expect(answer.total == 12)
        #expect(answer.items.map(\.entry) == [
            PersonEntry(id: "c1", name: "Nora Bing", viewedAt: Date(timeIntervalSince1970: 1_800_000_000), hasPhoto: true),
            PersonEntry(id: "c2", name: "Gunther", viewedAt: nil, hasPhoto: false),
        ])
    }

    @Test func `a person's face points at their photo under the instance, only when they have one`() {
        let withPhoto = PersonEntry(id: "c 1", name: "Nora Bing", viewedAt: nil, hasPhoto: true)
        let without = PersonEntry(id: "c2", name: "Gunther", viewedAt: nil, hasPhoto: false)

        #expect(withPhoto.face(vaultID: "v1", base: "https://monica.test/sub").avatarURL
            == URL(string: "https://monica.test/sub/api/v1/vaults/v1/contacts/c%201/avatar"))
        #expect(withPhoto.face(vaultID: "v1", base: nil).avatarURL == nil)
        #expect(without.face(vaultID: "v1", base: "https://monica.test").avatarURL == nil)
        #expect(without.face(vaultID: "v1", base: "https://monica.test").name == "Gunther")
    }

    // MARK: The copy

    @Test func `a section survives being written as JSON and read back`() throws {
        let sections = [
            DashboardSection(kind: .timeline, count: 5, entries: .timeline([TimelineEntry(
                id: "e1", name: "Trip", day: Day(year: 2024, month: 3, day: 1), precision: .month, participants: ["A"]
            )])),
            DashboardSection(kind: .attention, count: 1, entries: .attention([AttentionEntry(
                id: "o1", name: "Call", subject: .other(name: "Club"), day: Day(year: 2026, month: 1, day: 1), category: .overdue
            )])),
            DashboardSection(kind: .recent, count: 1, entries: .people([PersonEntry(
                id: "c1", name: "Nora", viewedAt: Date(timeIntervalSince1970: 1_800_000_000), hasPhoto: true
            )])),
        ]

        let read = try sections.map { try JSONDecoder().decode(DashboardSection.self, from: JSONEncoder().encode($0)) }

        #expect(read == sections)
    }

    @Test func `a section holding more than it shows asks for a link`() {
        let three = (1 ... 3).map { PersonEntry(id: "c\($0)", name: "P\($0)", viewedAt: nil, hasPhoto: false) }

        #expect(DashboardSection(kind: .favourites, count: 12, entries: .people(three)).hasMore)
        #expect(!DashboardSection(kind: .favourites, count: 3, entries: .people(three)).hasMore)
        #expect(!DashboardSection(kind: .favourites, count: 0, entries: .people([])).hasMore)
    }
}
