// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

struct WholeTimelineTests {
    private static func event(_ id: String, _ day: String?) -> TimelineEvent {
        TimelineEvent(id: id, title: id, day: day.flatMap(Day.init), precision: .day, place: nil, note: nil, others: [])
    }

    /// `count` past events, newest first, one a day back from 2026-12-01, named `p1`…
    private static func pastRows(_ range: ClosedRange<Int>, year: (Int) -> Int = { _ in 2026 }) -> [TimelineEvent] {
        range.map { event("p\($0)", "\(year($0))-06-01") }
    }

    private static let counts = TimelineCounts(upcoming: 2, past: 75, years: [2026: 40, 2025: 35])

    // MARK: Slices

    @Test func `a slice reads from and writes to the API's value`() {
        #expect(TimelineSlice(queryValue: "upcoming") == .upcoming)
        #expect(TimelineSlice(queryValue: "past") == .past)
        #expect(TimelineSlice(queryValue: "2024") == .year(2024))
        #expect(TimelineSlice(queryValue: "soon") == nil)
        #expect(TimelineSlice(queryValue: "24") == nil)
        #expect([TimelineSlice.upcoming, .past, .year(2024)].map(\.queryValue) == ["upcoming", "past", "2024"])
    }

    @Test func `the counts read each slice's count and leave out what is unknown`() {
        let counts = TimelineCounts([
            TimelineSliceResource(slice: "upcoming", lifeEvents: 2),
            TimelineSliceResource(slice: "past", lifeEvents: 14),
            TimelineSliceResource(slice: "2025", lifeEvents: 14),
            TimelineSliceResource(slice: "2024", lifeEvents: 0),
            TimelineSliceResource(slice: "later", lifeEvents: 9),
        ])

        #expect(counts == TimelineCounts(upcoming: 2, past: 14, years: [2025: 14]))
    }

    @Test func `the slices answer reads each slice's count, not the vault's total`() throws {
        let json = """
        {"data":[{"slice":"upcoming","count":2,"total":2},{"slice":"past","count":14,"total":27},\
        {"slice":"2025","count":14,"total":18},{"slice":7,"count":1}],"meta":{"total":29,"today":"2026-11-22"}}
        """

        let slices = try JSONDecoder().decode(ApiList<TimelineSliceResource>.self, from: Data(json.utf8)).items

        #expect(slices == [
            TimelineSliceResource(slice: "upcoming", lifeEvents: 2),
            TimelineSliceResource(slice: "past", lifeEvents: 14),
            TimelineSliceResource(slice: "2025", lifeEvents: 14),
        ])
    }

    @Test func `missing upcoming and past slices count nothing`() {
        #expect(TimelineCounts([]) == TimelineCounts(upcoming: 0, past: 0, years: [:]))
    }

    // MARK: The first load

    @Test func `the first load holds the first page of each slice`() {
        let timeline = WholeTimeline.first(
            counts: Self.counts,
            upcoming: TimelineRows(events: [Self.event("u1", "2027-01-01"), Self.event("u2", "2027-03-01")], total: 2),
            past: TimelineRows(events: Self.pastRows(1 ... 30), total: 75)
        )

        #expect(timeline.upcoming.map(\.id) == ["u1", "u2"])
        #expect(timeline.past.count == 30)
        #expect(timeline.upcomingProgress == SliceProgress(pagesLoaded: 1, isComplete: true))
        #expect(timeline.pastProgress == SliceProgress(pagesLoaded: 1, isComplete: false))
        #expect(timeline.next == TimelinePageRequest(slice: .past, page: 2))
        #expect(!timeline.isEmpty)
    }

    @Test func `while upcoming is not complete, its next page comes before the past`() {
        let timeline = WholeTimeline.first(
            counts: TimelineCounts(upcoming: 31, past: 3, years: [2026: 3]),
            upcoming: TimelineRows(events: (1 ... 30).map { Self.event("u\($0)", "2027-01-01") }, total: 31),
            past: TimelineRows(events: Self.pastRows(1 ... 3), total: 3)
        )

        #expect(timeline.past.isEmpty)
        #expect(timeline.pastProgress == SliceProgress())
        #expect(timeline.next == TimelinePageRequest(slice: .upcoming, page: 2))
    }

    @Test func `a contact without life events is empty and complete`() {
        let timeline = WholeTimeline.first(
            counts: TimelineCounts(),
            upcoming: TimelineRows(events: [], total: 0),
            past: TimelineRows(events: [], total: 0)
        )

        #expect(timeline.isEmpty)
        #expect(timeline.next == nil)
        #expect(timeline.sections.isEmpty)
    }

    // MARK: Merging later pages

    @Test func `a later page is appended and the last one completes the slice`() {
        var timeline = WholeTimeline.first(
            counts: Self.counts,
            upcoming: TimelineRows(events: [], total: 0),
            past: TimelineRows(events: Self.pastRows(1 ... 30), total: 75)
        )

        timeline = timeline.merging(Self.pastRows(31 ... 60), of: .past, total: 75)
        #expect(timeline.past.count == 60)
        #expect(timeline.next == TimelinePageRequest(slice: .past, page: 3))

        timeline = timeline.merging(Self.pastRows(61 ... 75), of: .past, total: 75)
        #expect(timeline.past.count == 75)
        #expect(timeline.pastProgress == SliceProgress(pagesLoaded: 3, isComplete: true))
        #expect(timeline.next == nil)
    }

    @Test func `a full page that reaches the total completes the slice`() {
        let timeline = WholeTimeline.first(
            counts: Self.counts,
            upcoming: TimelineRows(events: [], total: 0),
            past: TimelineRows(events: Self.pastRows(1 ... 30), total: 30)
        )

        #expect(timeline.pastProgress.isComplete)
        #expect(timeline.next == nil)
    }

    @Test func `an empty page completes the slice even when the total says more`() {
        var timeline = WholeTimeline.first(
            counts: Self.counts,
            upcoming: TimelineRows(events: [], total: 0),
            past: TimelineRows(events: Self.pastRows(1 ... 30), total: 75)
        )

        timeline = timeline.merging([], of: .past, total: 75)

        #expect(timeline.next == nil)
    }

    @Test func `a row already shown is not shown twice, and the next page still moves on`() {
        var timeline = WholeTimeline.first(
            counts: Self.counts,
            upcoming: TimelineRows(events: [], total: 0),
            past: TimelineRows(events: Self.pastRows(1 ... 30), total: 75)
        )

        // A life event added on the web pushed p30 onto the second page.
        timeline = timeline.merging(Self.pastRows(30 ... 59), of: .past, total: 76)

        #expect(timeline.past.count == 59)
        #expect(Set(timeline.past.map(\.id)).count == 59)
        #expect(timeline.next == TimelinePageRequest(slice: .past, page: 3))
    }

    @Test func `the past page asked while upcoming continues is dropped until upcoming ends`() {
        var timeline = WholeTimeline.first(
            counts: TimelineCounts(upcoming: 31, past: 3, years: [2026: 3]),
            upcoming: TimelineRows(events: (1 ... 30).map { Self.event("u\($0)", "2027-01-01") }, total: 31),
            past: TimelineRows(events: Self.pastRows(1 ... 3), total: 3)
        )

        timeline = timeline.merging([Self.event("u31", "2028-01-01")], of: .upcoming, total: 31)

        #expect(timeline.upcoming.count == 31)
        #expect(timeline.past.isEmpty)
        #expect(timeline.next == TimelinePageRequest(slice: .past, page: 1))

        timeline = timeline.merging(Self.pastRows(1 ... 3), of: .past, total: 3)
        #expect(timeline.past.count == 3)
        #expect(timeline.next == nil)
    }

    @Test func `a page of a year slice changes nothing`() {
        let timeline = WholeTimeline.first(
            counts: Self.counts,
            upcoming: TimelineRows(events: [], total: 0),
            past: TimelineRows(events: Self.pastRows(1 ... 3), total: 3)
        )

        #expect(timeline.merging(Self.pastRows(4 ... 5), of: .year(2026), total: 2) == timeline)
    }

    // MARK: Sections

    @Test func `sections put upcoming first, then each year with its full count`() {
        let timeline = WholeTimeline.first(
            counts: Self.counts,
            upcoming: TimelineRows(events: [Self.event("u1", "2027-01-01"), Self.event("u2", "2028-03-01")], total: 2),
            past: TimelineRows(events: Self.pastRows(1 ... 30) { $0 <= 20 ? 2026 : 2025 }, total: 75)
        )

        let sections = timeline.sections

        #expect(sections.map(\.kind) == [.upcoming, .year(2026), .year(2025)])
        #expect(sections.map(\.count) == [2, 40, 35])
        #expect(sections.map(\.events.count) == [2, 20, 10])
        #expect(sections.map(\.id) == ["upcoming", "2026", "2025"])
    }

    @Test func `a year split across two pages keeps one section`() {
        var timeline = WholeTimeline.first(
            counts: Self.counts,
            upcoming: TimelineRows(events: [], total: 0),
            past: TimelineRows(events: Self.pastRows(1 ... 30) { $0 <= 40 ? 2026 : 2025 }, total: 75)
        )
        timeline = timeline.merging(Self.pastRows(31 ... 60) { $0 <= 40 ? 2026 : 2025 }, of: .past, total: 75)

        let sections = timeline.sections

        #expect(sections.map(\.kind) == [.year(2026), .year(2025)])
        #expect(sections.map(\.events.count) == [40, 20])
        #expect(sections.map(\.count) == [40, 35])
    }

    @Test func `undated rows come last, counted by what is shown`() {
        let timeline = WholeTimeline.first(
            counts: TimelineCounts(upcoming: 0, past: 3, years: [2020: 1]),
            upcoming: TimelineRows(events: [], total: 0),
            past: TimelineRows(events: [Self.event("a", "not a day"), Self.event("b", "2020-01-01"), Self.event("c", nil)], total: 3)
        )

        let sections = timeline.sections

        #expect(sections.map(\.kind) == [.year(2020), .year(nil)])
        #expect(sections.map(\.count) == [1, 2])
        #expect(sections.last?.id == "undated")
    }

    @Test func `a year the instance did not count is counted by its rows`() {
        let timeline = WholeTimeline.first(
            counts: TimelineCounts(upcoming: 0, past: 1, years: [:]),
            upcoming: TimelineRows(events: [Self.event("u1", "2027-01-01")], total: 1),
            past: TimelineRows(events: [Self.event("b", "2020-01-01")], total: 1)
        )

        #expect(timeline.sections.map(\.count) == [1, 1])
    }

    @Test func `the whole timeline reads back what it wrote`() throws {
        let timeline = WholeTimeline.first(
            counts: Self.counts,
            upcoming: TimelineRows(events: [Self.event("u1", "2027-01-01")], total: 1),
            past: TimelineRows(events: Self.pastRows(1 ... 30), total: 75)
        )

        let data = try JSONEncoder().encode(timeline)

        #expect(try JSONDecoder().decode(WholeTimeline.self, from: data) == timeline)
    }
}
