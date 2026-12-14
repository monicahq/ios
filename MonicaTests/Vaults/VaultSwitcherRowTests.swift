// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

@testable import Monica
import Testing

struct VaultSwitcherRowTests {
    private let personal = Vault(id: "personal", name: "Personal", description: nil, colour: .blue, isDefault: true, contactCount: 12)
    private let work = Vault(id: "work", name: "Work", description: nil, colour: .green, isDefault: false, contactCount: 3)

    @Test func `the rows keep the order of the vaults`() {
        let rows = VaultSwitcherRow.rows(vaults: [work, personal], current: nil)

        #expect(rows.map(\.id) == ["work", "personal"])
    }

    @Test func `only the vault shown is the current one`() {
        let rows = VaultSwitcherRow.rows(vaults: [personal, work], current: "work")

        #expect(rows.map(\.isCurrent) == [false, true])
    }

    @Test func `no row is current while the vault is not known or not in the list`() {
        #expect(VaultSwitcherRow.rows(vaults: [personal, work], current: nil).allSatisfy { !$0.isCurrent })
        #expect(VaultSwitcherRow.rows(vaults: [personal, work], current: "gone").allSatisfy { !$0.isCurrent })
    }

    @Test func `no vaults give no rows and one vault gives one`() {
        #expect(VaultSwitcherRow.rows(vaults: [], current: "work").isEmpty)
        #expect(VaultSwitcherRow.rows(vaults: [work], current: "work").count == 1)
    }

    @Test func `the default vault says so after its contacts`() {
        let rows = VaultSwitcherRow.rows(vaults: [personal, work], current: nil)
        let defaultSubtitle = rows[0].subtitle
        let plainSubtitle = rows[1].subtitle

        #expect(defaultSubtitle.contains(" · "))
        #expect(!plainSubtitle.contains(" · "))
        #expect(defaultSubtitle.count > plainSubtitle.count)
    }

    @Test func `VoiceOver reads the name and the subtitle with pauses instead of the dot`() {
        let rows = VaultSwitcherRow.rows(vaults: [personal, work], current: nil)

        #expect(rows[0].accessibilityLabel.hasPrefix("Personal, "))
        #expect(!rows[0].accessibilityLabel.contains("·"))
        #expect(rows[0].accessibilityLabel.components(separatedBy: ", ").count == 3)
        #expect(rows[1].accessibilityLabel == "Work, \(rows[1].subtitle)")
    }
}
