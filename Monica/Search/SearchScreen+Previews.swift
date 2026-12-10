// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

// Every phase of the Search screen, in light, dark, the largest text size and French. See
// `specs/008-contact-search/contracts/ui.md`.

private enum Sample {
    static let now = Date(timeIntervalSince1970: 1_796_169_600)

    static let dwight = PersonFound(
        id: "dwight", name: "Dwight Schrute", vaultID: "work", vaultName: "Work", isArchived: false,
        matched: Match(label: "Employer", excerpt: "Schrute Farms")
    )
    static let creed = PersonFound(
        id: "creed", name: "Creed Bratton", vaultID: "work", vaultName: "Work", isArchived: true,
        matched: Match(label: "Hobby", excerpt: "Farming mung beans")
    )
    static let jim = PersonFound(
        id: "jim", name: "Jim Halpert", vaultID: "work", vaultName: "Work", isArchived: false,
        matched: Match(label: "Neighbour of", excerpt: nil)
    )
    static let pam = PersonFound(id: "pam", name: "Pam Beesly", vaultID: "family", vaultName: "Family", isArchived: false, matched: nil)

    static func state(
        _ phase: SearchPhase, query: String = "farm", scope: SearchScope = .vault, isLoadingMore: Bool = false,
        pageFailed: AuthError? = nil
    ) -> SearchUiState {
        var state = SearchUiState(
            vaultID: "work", query: query, scope: scope, phase: phase, isLoadingMore: isLoadingMore, pageFailed: pageFailed
        )
        state.answered = Answered(query: query, scope: scope, date: now)
        return state
    }

    static let found = state(.found(people: [dwight, creed, jim], total: 3, nextPage: nil))

    /// One state of each phase, to page through in the dark and largest-text previews.
    static let everyPhase: [SearchUiState] = [
        state(.idle, query: ""),
        state(.tooShort, query: "f"),
        state(.searching),
        found,
        state(.found(people: [dwight, creed], total: 30, nextPage: 2), isLoadingMore: true),
        state(.found(people: [dwight, creed], total: 30, nextPage: 2), pageFailed: .unreachable),
        state(.nothing, query: "pam"),
        state(.found(people: [pam], total: 1, nextPage: nil), query: "pam", scope: .account),
        state(.offline(people: [pam], since: now.addingTimeInterval(-3 * 3600)), query: "pam"),
        state(.offline(people: [], since: now.addingTimeInterval(-3 * 3600))),
        state(.needsConnection),
        state(.unavailable),
        state(.failed(.notAllowed)),
    ]
}

private struct Preview: View {
    let state: SearchUiState

    var body: some View {
        NavigationStack {
            SearchScreen(
                state: state, onQuery: { _ in }, onSubmit: {}, onScope: { _ in }, onTryAgain: {}, onLoadMore: {}, onRetryPage: {},
                now: Sample.now
            )
        }
    }
}

#Preview("Nothing searched yet") {
    Preview(state: Sample.state(.idle, query: ""))
}

#Preview("Nothing searched yet, dark") {
    Preview(state: Sample.state(.idle, query: ""))
        .preferredColorScheme(.dark)
}

#Preview("Too short") {
    Preview(state: Sample.state(.tooShort, query: "f"))
}

#Preview("Searching") {
    Preview(state: Sample.state(.searching))
}

#Preview("Found") {
    Preview(state: Sample.found)
}

#Preview("Found, dark") {
    Preview(state: Sample.found)
        .preferredColorScheme(.dark)
}

#Preview("Found, largest text") {
    Preview(state: Sample.found)
        .dynamicTypeSize(.accessibility5)
}

#Preview("Found, French") {
    Preview(state: Sample.found)
        .environment(\.locale, Locale(identifier: "fr"))
}

#Preview("Found, next page loading") {
    Preview(state: Sample.state(.found(people: [Sample.dwight, Sample.creed], total: 30, nextPage: 2), isLoadingMore: true))
}

#Preview("Found, page failed") {
    Preview(state: Sample.state(.found(people: [Sample.dwight, Sample.creed], total: 30, nextPage: 2), pageFailed: .unreachable))
}

#Preview("Nothing matches") {
    Preview(state: Sample.state(.nothing, query: "pam"))
}

#Preview("Every vault") {
    Preview(state: Sample.state(.found(people: [Sample.pam], total: 1, nextPage: nil), query: "pam", scope: .account))
}

#Preview("Every vault, nothing matches, French") {
    Preview(state: Sample.state(.nothing, query: "zz", scope: .account))
        .environment(\.locale, Locale(identifier: "fr"))
}

#Preview("Offline") {
    Preview(state: Sample.state(
        .offline(people: [Sample.pam], since: Sample.now.addingTimeInterval(-3 * 3600)),
        query: "pam"
    ))
}

#Preview("Offline, dark, largest text") {
    Preview(state: Sample.state(
        .offline(people: [Sample.pam], since: Sample.now.addingTimeInterval(-3 * 3600)),
        query: "pam"
    ))
    .preferredColorScheme(.dark)
    .dynamicTypeSize(.accessibility5)
}

#Preview("Offline, nobody kept matches") {
    Preview(state: Sample.state(.offline(people: [], since: Sample.now.addingTimeInterval(-3 * 3600))))
}

#Preview("Needs a connection") {
    Preview(state: Sample.state(.needsConnection))
}

#Preview("Search unavailable") {
    Preview(state: Sample.state(.unavailable))
}

#Preview("Search unavailable, French, dark") {
    Preview(state: Sample.state(.unavailable))
        .environment(\.locale, Locale(identifier: "fr"))
        .preferredColorScheme(.dark)
}

#Preview("Failed") {
    Preview(state: Sample.state(.failed(.notAllowed)))
}

#Preview("Every state, dark") {
    TabView {
        ForEach(Array(Sample.everyPhase.enumerated()), id: \.offset) { _, state in
            Preview(state: state)
        }
    }
    .tabViewStyle(.page)
    .preferredColorScheme(.dark)
}

#Preview("Every state, largest text") {
    TabView {
        ForEach(Array(Sample.everyPhase.enumerated()), id: \.offset) { _, state in
            Preview(state: state)
        }
    }
    .tabViewStyle(.page)
    .dynamicTypeSize(.accessibility5)
}
