// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// A slice of a vault's timeline, as `GET …/life-events?slice=` and `…/life-event-slices` name it:
/// what is dated today or later, everything before today, or one year before today. See
/// `specs/015-contact-timeline/data-model.md`.
enum TimelineSlice: Hashable, Codable, Sendable {
    case upcoming
    case past
    case year(Int)

    /// Nil for a value the API does not define.
    init?(queryValue: String) {
        switch queryValue {
        case "upcoming": self = .upcoming
        case "past": self = .past
        default:
            guard queryValue.count == 4, let year = Int(queryValue) else { return nil }
            self = .year(year)
        }
    }

    var queryValue: String {
        switch self {
        case .upcoming: "upcoming"
        case .past: "past"
        case let .year(year): String(year)
        }
    }
}

/// How many of a contact's life events each slice holds in all, so a heading shows its full count
/// before its rows are loaded.
struct TimelineCounts: Hashable, Codable, Sendable {
    var upcoming = 0
    var past = 0
    /// Years holding at least one of the contact's past life events.
    var years: [Int: Int] = [:]
}

/// How far one slice is loaded.
struct SliceProgress: Hashable, Codable, Sendable {
    var pagesLoaded = 0
    /// A short or empty page came back, or the rows asked reached the instance's total.
    var isComplete = false
}

/// One page of a slice as the instance answered it.
struct TimelineRows: Hashable, Sendable {
    let events: [TimelineEvent]
    /// `meta.total`: how many the slice holds.
    let total: Int
}

/// The next page to ask.
struct TimelinePageRequest: Hashable, Sendable {
    let slice: TimelineSlice
    let page: Int
}

/// A heading of the whole timeline and its rows.
struct TimelineSection: Hashable, Identifiable {
    enum Kind: Hashable {
        case upcoming
        /// Nil for life events without a readable day.
        case year(Int?)
    }

    let kind: Kind
    /// How many life events the heading holds in all, loaded or not.
    let count: Int
    let events: [TimelineEvent]

    var id: String {
        switch kind {
        case .upcoming: "upcoming"
        case let .year(year?): String(year)
        case .year(nil): "undated"
        }
    }
}

/// A contact's whole timeline as far as it is loaded: upcoming life events nearest first, then past
/// ones newest first, a page of each slice at a time. Upcoming is loaded to its end before the past
/// is shown. See `specs/015-contact-timeline/research.md`, R1 and R2.
struct WholeTimeline: Hashable, Codable, Sendable {
    /// Rows asked per page, as on the web (`ContactTimelineBlock::PER_PAGE`).
    static let pageSize = 30

    var counts: TimelineCounts
    var upcoming: [TimelineEvent] = []
    var past: [TimelineEvent] = []
    var upcomingProgress = SliceProgress()
    var pastProgress = SliceProgress()

    /// The first load: the counts and the first page of both slices.
    static func first(counts: TimelineCounts, upcoming: TimelineRows, past: TimelineRows) -> WholeTimeline {
        WholeTimeline(counts: counts)
            .merging(upcoming.events, of: .upcoming, total: upcoming.total)
            .merging(past.events, of: .past, total: past.total)
    }

    /// The next page of `slice` added: rows already shown are skipped, and the slice is complete when
    /// the page is short or reaches `total`. A past page that comes while upcoming goes on is
    /// dropped, to be asked again once upcoming ends. A year slice changes nothing.
    func merging(_ events: [TimelineEvent], of slice: TimelineSlice, total: Int) -> WholeTimeline {
        var timeline = self
        let shown = Set((upcoming + past).map(\.id))
        let new = events.filter { !shown.contains($0.id) }
        switch slice {
        case .upcoming:
            timeline.upcoming += new
            timeline.upcomingProgress = Self.progress(after: upcomingProgress, rows: events.count, total: total)
        case .past:
            guard upcomingProgress.isComplete else { return self }
            timeline.past += new
            timeline.pastProgress = Self.progress(after: pastProgress, rows: events.count, total: total)
        case .year:
            return self
        }
        return timeline
    }

    private static func progress(after progress: SliceProgress, rows: Int, total: Int) -> SliceProgress {
        let pages = progress.pagesLoaded + 1
        return SliceProgress(pagesLoaded: pages, isComplete: rows < pageSize || pages * pageSize >= total)
    }

    /// The page to ask next; nil once everything is loaded.
    var next: TimelinePageRequest? {
        if !upcomingProgress.isComplete {
            return TimelinePageRequest(slice: .upcoming, page: upcomingProgress.pagesLoaded + 1)
        }
        if !pastProgress.isComplete {
            return TimelinePageRequest(slice: .past, page: pastProgress.pagesLoaded + 1)
        }
        return nil
    }

    /// No life event at all.
    var isEmpty: Bool {
        upcoming.isEmpty && past.isEmpty && next == nil
    }

    /// Upcoming first, then each year of the past, newest first, undated last; each with the count
    /// the instance gives, or its rows' count when it gives none.
    var sections: [TimelineSection] {
        var sections: [TimelineSection] = []
        if !upcoming.isEmpty {
            sections.append(TimelineSection(kind: .upcoming, count: max(counts.upcoming, upcoming.count), events: upcoming))
        }
        for year in timelineYears(past) {
            let count = year.year.flatMap { counts.years[$0] } ?? year.events.count
            sections.append(TimelineSection(kind: .year(year.year), count: max(count, year.events.count), events: year.events))
        }
        return sections
    }
}

/// Life events by year, newest year first, in the instance's order within a year. Events without a
/// readable day come last, under a nil year.
func timelineYears(_ events: [TimelineEvent]) -> [(year: Int?, events: [TimelineEvent])] {
    var years: [(year: Int?, events: [TimelineEvent])] = []
    for event in events {
        let year = event.day?.year
        if let index = years.firstIndex(where: { $0.year == year }) {
            years[index].events.append(event)
        } else {
            years.append((year, [event]))
        }
    }
    return years.sorted { lhs, rhs in
        switch (lhs.year, rhs.year) {
        case let (left?, right?): left > right
        case (.some, nil): true
        default: false
        }
    }
}
