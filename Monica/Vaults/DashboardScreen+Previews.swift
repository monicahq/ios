// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

// The dashboard's states, as `DashboardViewModel` produces them, to check by eye in light, dark and
// at the largest text size.

private enum Sample {
    static let today = Date(timeIntervalSince1970: 1_796_212_800) // 2026-12-02
    static let personal = Vault(
        id: "personal", name: "Personal", description: nil, colour: .blue, isDefault: true, contactCount: 25
    )
    static let vaults = [
        personal,
        Vault(id: "family", name: "Family", description: nil, colour: .green, isDefault: false, contactCount: 12),
        Vault(id: "work", name: "Work", description: nil, colour: .ochre, isDefault: false, contactCount: 41),
    ]

    static let timeline = DashboardSection(kind: .timeline, count: 656, entries: .timeline([
        TimelineEntry(
            id: "e1",
            name: "Trip to London",
            day: Day(year: 2026, month: 11, day: 28),
            precision: .day,
            participants: ["Phoebe Buffay", "Richard Burke"]
        ),
        TimelineEntry(
            id: "e2",
            name: "Cooking class",
            day: Day(year: 2026, month: 11, day: 18),
            precision: .day,
            participants: ["Gunther", "Joey Tribbiani"]
        ),
        TimelineEntry(
            id: "e3",
            name: "Moved into a new apartment",
            day: Day(year: 2024, month: 3, day: 1),
            precision: .month,
            participants: ["Rachel Green", "Erica Bing", "Nora Bing", "Helena Bing", "Janice Litman"]
        ),
    ]))
    static let attention = DashboardSection(kind: .attention, count: 3, entries: .attention([
        AttentionEntry(
            id: "o1",
            name: "Call Joey about the audition",
            subject: .contact(id: "joey", name: "Joey Tribbiani"),
            day: Day(year: 2026, month: 11, day: 30),
            category: .overdue
        ),
        AttentionEntry(
            id: "o2",
            name: "Rachel Green's birthday",
            subject: .contact(id: "rachel", name: "Rachel Green"),
            day: Day(year: 2026, month: 12, day: 5),
            category: .upcoming
        ),
        AttentionEntry(
            id: "o3",
            name: "Book club night",
            subject: .other(name: "Book club"),
            day: Day(year: 2026, month: 12, day: 8),
            category: .upcoming
        ),
    ]))
    static let favourites = DashboardSection(kind: .favourites, count: 12, entries: .people([
        PersonEntry(id: "p1", name: "Phoebe Buffay", viewedAt: nil, hasPhoto: false),
        PersonEntry(id: "p2", name: "Rachel Green", viewedAt: nil, hasPhoto: false),
        PersonEntry(id: "p3", name: "Judy Geller", viewedAt: nil, hasPhoto: false),
    ]))
    static let recent = DashboardSection(kind: .recent, count: 2, entries: .people([
        PersonEntry(id: "p4", name: "Nora Bing", viewedAt: today, hasPhoto: false),
        PersonEntry(id: "p5", name: "Emma Geller Green", viewedAt: today.addingTimeInterval(-86400), hasPhoto: false),
    ]))

    static func state(
        stale: Date? = nil,
        sections overrides: [DashboardSectionKind: SectionState] = [:],
        folded: Set<DashboardSectionKind> = []
    ) -> DashboardUiState {
        var state = DashboardUiState()
        state.vault = .loaded(personal, staleSince: stale)
        state.vaults = vaults
        state.folded = folded
        state.sections = [
            .timeline: .loaded(timeline, staleSince: stale),
            .attention: .loaded(attention, staleSince: stale),
            .favourites: .loaded(favourites, staleSince: stale),
            .recent: .loaded(recent, staleSince: stale),
        ].merging(overrides) { $1 }
        return state
    }

    static var empty: DashboardUiState {
        state(sections: [
            .timeline: .loaded(DashboardSection(kind: .timeline, count: 0, entries: .timeline([])), staleSince: nil),
            .attention: .loaded(DashboardSection(kind: .attention, count: 0, entries: .attention([])), staleSince: nil),
            .favourites: .loaded(DashboardSection(kind: .favourites, count: 0, entries: .people([])), staleSince: nil),
            .recent: .loaded(DashboardSection(kind: .recent, count: 0, entries: .people([])), staleSince: nil),
        ])
    }
}

private struct Preview: View {
    let state: DashboardUiState

    var body: some View {
        NavigationStack {
            DashboardScreen(
                state: state, account: AccountBadge(name: "Ross Geller"),
                onToggle: { _ in }, onRetry: { _ in }, onTryAgain: {}, onAccount: {}, onSwitchVault: { _ in }, onAllVaults: {},
                onSearch: {}, now: Sample.today
            )
            .safeAreaInset(edge: .bottom, spacing: 0) { VaultTabBarView(selection: .dashboard) { _ in } }
        }
    }
}

#Preview("Dashboard") {
    Preview(state: Sample.state())
}

#Preview("Dashboard, dark") {
    Preview(state: Sample.state())
        .preferredColorScheme(.dark)
}

#Preview("Dashboard, largest text") {
    Preview(state: Sample.state())
        .dynamicTypeSize(.accessibility5)
}

#Preview("Folded") {
    Preview(state: Sample.state(folded: [.timeline, .favourites]))
}

#Preview("Empty vault, dark") {
    Preview(state: Sample.empty)
        .preferredColorScheme(.dark)
}

#Preview("Loading") {
    var state = DashboardUiState()
    state.vault = .loaded(Sample.personal, staleSince: nil)
    return Preview(state: state)
}

#Preview("Vault loading") {
    Preview(state: DashboardUiState())
}

#Preview("Vault failed") {
    var state = DashboardUiState()
    state.vault = .failed(.unreachable)
    return Preview(state: state)
}

#Preview("One section failed, older instance") {
    Preview(state: Sample.state(sections: [.favourites: .failed(.unreachable), .recent: .unavailable]))
}

#Preview("One section failed, dark") {
    Preview(state: Sample.state(sections: [.timeline: .failed(.unreachable)]))
        .preferredColorScheme(.dark)
}

#Preview("Offline") {
    Preview(state: Sample.state(stale: Sample.today.addingTimeInterval(-3 * 3600)))
}

#Preview("Offline, dark, largest text") {
    Preview(state: Sample.state(stale: Sample.today.addingTimeInterval(-3 * 3600)))
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}

#Preview("Not found, dark") {
    var state = DashboardUiState()
    state.vault = .notFound
    return Preview(state: state)
        .preferredColorScheme(.dark)
}
