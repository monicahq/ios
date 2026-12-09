// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

#if DEBUG
    import SwiftUI

    // The whole timeline's states, as `ContactTimelineViewModel` produces them, to check by eye in
    // light, dark, French and at the largest text size. The rows are the fake instance's answers for
    // Chandler Bing and the 75 life events of Gunther Central.

    @MainActor
    private enum Sample {
        static let now = Date(timeIntervalSince1970: 1_796_212_800) // 2026-12-02

        static func rows(_ items: [String], contactID: String) -> TimelineRows {
            let json = #"{"data":[\#(items.joined(separator: ","))],"meta":{"page":1,"total":\#(items.count)}}"#
            let page = try? JSONDecoder().decode(ApiPage<LifeEventResource>.self, from: Data(json.utf8))
            return TimelineRows(events: (page?.items ?? []).map { $0.event(contactID: contactID) }, total: items.count)
        }

        static let chandler = WholeTimeline.first(
            counts: TimelineCounts(upcoming: 2, past: 6, years: [2009: 2, 2008: 2, 2006: 2]),
            upcoming: rows(FakeMonica.chandler.upcomingLifeEvents, contactID: "chandlerbing"),
            past: rows(FakeMonica.chandler.lifeEvents, contactID: "chandlerbing")
        )

        /// The first 30 of Gunther's 75: more to load.
        static let gunther = WholeTimeline.first(
            counts: TimelineCounts(upcoming: 0, past: 75, years: [2026: 20, 2025: 20, 2024: 20, 2023: 15]),
            upcoming: TimelineRows(events: [], total: 0),
            past: TimelineRows(events: rows(Array(FakeMonica.longTimeline.lifeEvents.prefix(30)), contactID: "gunther").events, total: 75)
        )

        static let empty = WholeTimeline.first(
            counts: TimelineCounts(),
            upcoming: TimelineRows(events: [], total: 0),
            past: TimelineRows(events: [], total: 0)
        )

        static func state(
            _ timeline: PartState<WholeTimeline>, name: String? = "Chandler Bing", more: MoreState = .idle
        ) -> ContactTimelineUiState {
            ContactTimelineUiState(name: name, timeline: timeline, more: more)
        }
    }

    @MainActor
    private func screen(_ state: ContactTimelineUiState) -> some View {
        NavigationStack {
            ContactTimelineScreen(state: state)
        }
    }

    #Preview("Upcoming and three years") {
        screen(Sample.state(.loaded(Sample.chandler, staleSince: nil)))
    }

    #Preview("Upcoming and three years, dark") {
        screen(Sample.state(.loaded(Sample.chandler, staleSince: nil)))
            .preferredColorScheme(.dark)
    }

    #Preview("Upcoming and three years, largest text") {
        screen(Sample.state(.loaded(Sample.chandler, staleSince: nil)))
            .dynamicTypeSize(.accessibility5)
    }

    #Preview("Upcoming and three years, French") {
        screen(Sample.state(.loaded(Sample.chandler, staleSince: nil)))
            .environment(\.locale, Locale(identifier: "fr"))
    }

    #Preview("Not up to date") {
        screen(Sample.state(.loaded(Sample.chandler, staleSince: Sample.now.addingTimeInterval(-3 * 3600))))
    }

    #Preview("More to load") {
        screen(Sample.state(.loaded(Sample.gunther, staleSince: nil), name: "Gunther Central", more: .loading))
    }

    #Preview("Next page failed, dark") {
        screen(Sample.state(.loaded(Sample.gunther, staleSince: nil), name: "Gunther Central", more: .failed(.unreachable)))
            .preferredColorScheme(.dark)
    }

    #Preview("Empty") {
        screen(Sample.state(.loaded(Sample.empty, staleSince: nil), name: "Ross Geller"))
    }

    #Preview("Empty, French, no name kept") {
        screen(Sample.state(.loaded(Sample.empty, staleSince: nil), name: nil))
            .environment(\.locale, Locale(identifier: "fr"))
    }

    #Preview("Loading") {
        screen(Sample.state(.loading, name: nil))
    }

    #Preview("Failed") {
        screen(Sample.state(.failed(.unreachable)))
    }

    #Preview("Not found, dark") {
        screen(Sample.state(.notFound))
            .preferredColorScheme(.dark)
    }

    #Preview("Not up to date, dark") {
        screen(Sample.state(.loaded(Sample.chandler, staleSince: Sample.now.addingTimeInterval(-3 * 3600))))
            .preferredColorScheme(.dark)
    }

    #Preview("More to load, dark") {
        screen(Sample.state(.loaded(Sample.gunther, staleSince: nil), name: "Gunther Central", more: .loading))
            .preferredColorScheme(.dark)
    }

    #Preview("Next page failed") {
        screen(Sample.state(.loaded(Sample.gunther, staleSince: nil), name: "Gunther Central", more: .failed(.unreachable)))
    }

    #Preview("Empty, dark") {
        screen(Sample.state(.loaded(Sample.empty, staleSince: nil), name: "Ross Geller"))
            .preferredColorScheme(.dark)
    }

    #Preview("Loading, dark") {
        screen(Sample.state(.loading, name: nil))
            .preferredColorScheme(.dark)
    }

    #Preview("Failed, dark") {
        screen(Sample.state(.failed(.unreachable)))
            .preferredColorScheme(.dark)
    }

    #Preview("Not found") {
        screen(Sample.state(.notFound))
    }
#endif
