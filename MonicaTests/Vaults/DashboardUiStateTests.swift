// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

@testable import Monica
import Testing

struct DashboardUiStateTests {
    @Test func `only the rows of Favourite people and Recently viewed open a contact`() {
        #expect(DashboardSectionKind.favourites.opensContacts)
        #expect(DashboardSectionKind.recent.opensContacts)
        #expect(!DashboardSectionKind.timeline.opensContacts)
        #expect(!DashboardSectionKind.attention.opensContacts)
    }
}
