// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

// The People screen's states, as `PeopleViewModel` produces them, to check by eye in light, dark and
// at the largest text size.

private enum Sample {
    static let today = Date(timeIntervalSince1970: 1_796_212_800) // 2026-12-02
    static let personal = Vault(
        id: "personal", name: "Personal", description: nil, colour: .blue, isDefault: true, contactCount: 25
    )

    static func person(
        _ name: String, _ detail: String?, daysAgo: Int?, favourite: Bool = false, partial: Bool = false, isMe: Bool = false
    ) -> ContactRow {
        let day = daysAgo.flatMap { Calendar.current.date(byAdding: .day, value: -$0, to: today) }.map { Day($0, calendar: .current) }
        return ContactRow(
            id: name, name: name, nickname: nil, isFavourite: favourite, isPartial: partial, isMe: isMe,
            detail: detail, lastSpoke: day, hasPhoto: false
        )
    }

    /// The design's people.
    static let people = [
        person("Ben Geller", "ben@geller.com", daysAgo: 60),
        person("Carol Willick", "carol@willick.com", daysAgo: 150),
        person("Chandler Bing", "chandler@bing.com", daysAgo: 1),
        person("Emma Geller Green", nil, daysAgo: 21),
        person("Erica Bing", "erica@bing.com", daysAgo: 14),
        person("Gunther", "gunther@centralperk.com", daysAgo: 14),
        person("Judy Geller", "judy@geller.com", daysAgo: 28, favourite: true),
        person("Mr. Heckles", "Neighbour", daysAgo: nil, partial: true),
        person("Nora Bing", "nora@bing.com", daysAgo: 0),
        person("Phoebe Buffay", "phoebe@buffay.com", daysAgo: 4, favourite: true),
        person("Rachel Green", "rachel@green.com", daysAgo: 14, favourite: true),
        person("Regis Freyd", nil, daysAgo: nil, isMe: true),
        person("Ross Geller", "ross@geller.com", daysAgo: 30),
        person("Ursula Buffay", "ursula@buffay.com", daysAgo: 365),
    ]

    static func state(
        _ list: ListState = .loaded(rows: people, total: people.count, staleSince: nil),
        query: String = "",
        filter: ContactFilter = .all,
        pageFailed: AuthError? = nil,
        vault: VaultState = .loaded(personal, staleSince: nil)
    ) -> PeopleUiState {
        var state = PeopleUiState()
        state.vault = vault
        state.vaults = [personal]
        state.list = list
        state.query = query
        state.filter = filter
        state.pageFailed = pageFailed
        return state
    }
}

private struct Preview: View {
    let state: PeopleUiState

    var body: some View {
        NavigationStack {
            PeopleScreen(
                state: state, account: AccountBadge(name: "Regis Freyd"),
                onQuery: { _ in }, onFilter: { _ in }, onLoadMore: {}, onRetryPage: {}, onTryAgain: {}, onRowAppear: { _ in },
                onAccount: {}, onSwitchVault: { _ in }, onAllVaults: {},
                now: Sample.today
            )
            .safeAreaInset(edge: .bottom, spacing: 0) { VaultTabBarView(selection: .people) { _ in } }
        }
    }
}

#Preview("People") {
    Preview(state: Sample.state())
}

#Preview("People, dark") {
    Preview(state: Sample.state())
        .preferredColorScheme(.dark)
}

#Preview("People, largest text") {
    Preview(state: Sample.state())
        .dynamicTypeSize(.accessibility5)
}

#Preview("Searching") {
    Preview(state: Sample.state(.loaded(rows: [Sample.people[12]], total: 1, staleSince: nil), query: "ross"))
}

#Preview("No results") {
    Preview(state: Sample.state(.loaded(rows: [], total: 0, staleSince: nil), query: "zzzz"))
}

#Preview("Favourites") {
    let favourites = Sample.people.filter(\.isFavourite)
    return Preview(state: Sample.state(.loaded(rows: favourites, total: favourites.count, staleSince: nil), filter: .favourites))
}

#Preview("Nobody, dark") {
    Preview(state: Sample.state(.loaded(rows: [], total: 0, staleSince: nil)))
        .preferredColorScheme(.dark)
}

#Preview("Loading") {
    Preview(state: Sample.state(.loading))
}

#Preview("Failed") {
    Preview(state: Sample.state(.failed(.unreachable)))
}

#Preview("A later page failed") {
    Preview(state: Sample.state(.loaded(rows: Sample.people, total: 140, staleSince: nil), pageFailed: .unreachable))
}

#Preview("Offline copy") {
    Preview(state: Sample.state(.loaded(rows: Sample.people, total: 14, staleSince: Sample.today.addingTimeInterval(-3 * 3600))))
}

#Preview("Failed, dark") {
    Preview(state: Sample.state(.failed(.unreachable)))
        .preferredColorScheme(.dark)
}

#Preview("A later page failed, dark") {
    Preview(state: Sample.state(.loaded(rows: Sample.people, total: 140, staleSince: nil), pageFailed: .unreachable))
        .preferredColorScheme(.dark)
}

#Preview("Offline copy, dark") {
    Preview(state: Sample.state(.loaded(rows: Sample.people, total: 14, staleSince: Sample.today.addingTimeInterval(-3 * 3600))))
        .preferredColorScheme(.dark)
}

#Preview("Vault deleted") {
    Preview(state: Sample.state(vault: .notFound))
}
