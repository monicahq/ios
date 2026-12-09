// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

extension Harness {
    /// Signed in to the three vaults of the fake with the search's people
    /// (`FakeMonica.searchDashboards`), the vaults list loaded (so the copy holds their names).
    func signedInToSearch(from vaultID: String = "work") async throws -> SearchViewModel {
        monica.settings.vaults = FakeMonica.threeVaults
        monica.settings.dashboards = FakeMonica.searchDashboards
        try await signIn()
        _ = try await vaultRepository.vaults()
        return search(from: vaultID)
    }

    /// The Search screen of vault `vaultID`, searching without waiting.
    func search(from vaultID: String) -> SearchViewModel {
        SearchViewModel(vaultID: vaultID, search: searchRepository, contacts: contactRepository, vaults: vaultRepository, pause: { _ in })
    }

    /// The texts and scopes the search route was asked, in order.
    var searchesAsked: [String] {
        monica.requests.compactMap { request -> String? in
            guard request.url.path().hasSuffix("/search") else { return nil }
            let items = URLComponents(url: request.url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            func value(_ name: String) -> String {
                items.first { $0.name == name }?.value ?? ""
            }
            return "\(value("query")) \(value("scope")) \(value("page"))"
        }
    }
}

extension SearchViewModel {
    /// Types `text` and waits for its answer.
    func search(_ text: String) async {
        setQuery(text)
        await searchFinished()
    }

    /// The names of the people shown, in order.
    var names: [String] {
        state.people.map(\.name)
    }
}
