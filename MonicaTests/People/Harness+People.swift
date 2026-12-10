// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

extension Harness {
    /// Signed in to the three vaults of the fake, the vaults list loaded (so the copy holds them):
    /// `personal` holds the design's 25 people, `work` 150 people, `family` nobody.
    func signedInToPeople(id: String = "personal") async throws -> PeopleViewModel {
        monica.settings.vaults = FakeMonica.threeVaults
        monica.settings.dashboards = [
            "personal": FakeMonica.Dashboard(contacts: FakeMonica.peopleOfTheDesign),
            "work": FakeMonica.Dashboard(contacts: FakeMonica.manyPeople(150)),
        ]
        try await signIn()
        _ = try await vaultRepository.vaults()
        return people(id: id)
    }

    /// The People list of vault `id`, searching without waiting.
    func people(id: String) -> PeopleViewModel {
        PeopleViewModel(id: id, vaults: vaultRepository, contacts: contactRepository, avatars: avatarRepository, pause: { _ in })
    }

    /// Answers the contacts route for `filter` after a moment, with one person.
    func slowly(filter: String, answering name: String) {
        monica.settings.override = { request in
            guard request.url.path().hasSuffix("/contacts"), request.url.query()?.contains("filter=\(filter)") == true else { return nil }
            return .delayed(0.3, .json(200, """
            {"data":[{"type":"contact","id":"slow","attributes":{"name":"\(name)"}}],"meta":{"page":1,"total":1}}
            """))
        }
    }
}

extension PeopleViewModel {
    /// The names of the people shown, in order.
    var names: [String] {
        state.rows.map(\.name)
    }
}
