// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

@testable import Monica
import Testing

struct VaultDestinationTests {
    @Test func `a vault opened from the list starts on its dashboard`() {
        #expect(VaultDestination(id: "personal").tab == .dashboard)
    }

    @Test func `another vault chosen in the menu opens on the same tab`() {
        let here = VaultDestination(id: "personal", tab: .people)

        #expect(here.switching(to: "work", on: .people) == VaultDestination(id: "work", tab: .people))
        #expect(here.switching(to: "work", on: .dashboard) == VaultDestination(id: "work", tab: .dashboard))
        #expect(here.switching(to: "work", on: .knowledge) == VaultDestination(id: "work", tab: .knowledge))
    }

    @Test func `choosing the vault shown changes nothing`() {
        #expect(VaultDestination(id: "personal").switching(to: "personal", on: .people) == nil)
    }

    @Test func `a vault and its search are two places of the stack, the search above`() {
        let path: [VaultsDestination] = [.vault(VaultDestination(id: "work")), .search(SearchDestination(vaultID: "work"))]

        #expect(path.count == Set(path).count)
        #expect(path.last == .search(SearchDestination(vaultID: "work")))
    }

    @Test func `a contact opens above a vault, its search or another contact`() {
        let chandler = VaultsDestination.contact(ContactDestination(vaultID: "personal", contactID: "chandlerbing"))
        let helena = VaultsDestination.contact(ContactDestination(vaultID: "personal", contactID: "helenabing"))
        let vault = VaultsDestination.vault(VaultDestination(id: "personal"))
        let search = VaultsDestination.search(SearchDestination(vaultID: "personal"))

        #expect([vault] + [chandler] == [vault, chandler])
        #expect([vault, search, chandler].last == chandler)
        #expect([vault, chandler, helena].count == 3)
        #expect(chandler != helena)
    }

    @Test func `a tab of a contact's page leads back to the vault below`() {
        let vault = VaultsDestination.vault(VaultDestination(id: "personal", tab: .people))
        let chandler = VaultsDestination.contact(ContactDestination(vaultID: "personal", contactID: "chandlerbing"))
        let helena = VaultsDestination.contact(ContactDestination(vaultID: "personal", contactID: "helenabing"))
        let search = VaultsDestination.search(SearchDestination(vaultID: "personal"))

        #expect([vault, chandler].backToVault() == [vault])
        #expect([vault, chandler, helena].backToVault() == [vault])
        #expect([vault, search, chandler].backToVault() == [vault])
    }

    @Test func `a path without a vault stays as it is`() {
        let chandler = VaultsDestination.contact(ContactDestination(vaultID: "personal", contactID: "chandlerbing"))

        #expect([chandler].backToVault() == [chandler])
        #expect([VaultsDestination]().backToVault() == [])
    }

    @Test func `opening a contact puts its page on top of the path`() {
        let vault = VaultsDestination.vault(VaultDestination(id: "personal"))
        let search = VaultsDestination.search(SearchDestination(vaultID: "personal"))
        let chandler = ContactDestination(vaultID: "personal", contactID: "chandlerbing")
        let helena = ContactDestination(vaultID: "personal", contactID: "helenabing")

        #expect([vault].opening(chandler) == [vault, .contact(chandler)])
        #expect([vault, search].opening(chandler) == [vault, search, .contact(chandler)])
        #expect([vault, .contact(helena)].opening(chandler) == [vault, .contact(helena), .contact(chandler)])
    }

    @Test func `a contact tapped twice opens once`() {
        let vault = VaultsDestination.vault(VaultDestination(id: "personal"))
        let chandler = ContactDestination(vaultID: "personal", contactID: "chandlerbing")

        #expect([vault, .contact(chandler)].opening(chandler) == [vault, .contact(chandler)])
    }

    @Test func `the same contact id in another vault is another page`() {
        let vault = VaultsDestination.vault(VaultDestination(id: "personal"))
        let personal = ContactDestination(vaultID: "personal", contactID: "chandlerbing")
        let work = ContactDestination(vaultID: "work", contactID: "chandlerbing")

        #expect([vault, .contact(personal)].opening(work).count == 3)
    }

    @Test func `a deleted contact's pages leave the path, the rest stays in order`() {
        let vault = VaultsDestination.vault(VaultDestination(id: "personal"))
        let search = VaultsDestination.search(SearchDestination(vaultID: "personal"))
        let chandler = ContactDestination(vaultID: "personal", contactID: "chandlerbing")
        let ross = ContactDestination(vaultID: "personal", contactID: "rossgeller")

        let path: [VaultsDestination] = [vault, .contact(chandler), search, .contact(ross), .contact(chandler)]

        #expect(path.removingContact(chandler) == [vault, search, .contact(ross)])
        #expect([vault, .contact(ross)].removingContact(chandler) == [vault, .contact(ross)])
    }

    @Test func `a deleted contact's whole timeline leaves the path too`() {
        let vault = VaultsDestination.vault(VaultDestination(id: "personal"))
        let chandler = ContactDestination(vaultID: "personal", contactID: "chandlerbing")
        let ross = ContactDestination(vaultID: "personal", contactID: "rossgeller")

        let path: [VaultsDestination] = [vault, .contact(ross), .timeline(ross), .contact(chandler), .timeline(chandler)]

        #expect(path.removingContact(chandler) == [vault, .contact(ross), .timeline(ross)])
    }

    @Test func `the whole timeline opens above the contact's page, once`() {
        let vault = VaultsDestination.vault(VaultDestination(id: "personal"))
        let chandler = ContactDestination(vaultID: "personal", contactID: "chandlerbing")

        let opened = [vault, .contact(chandler)].openingTimeline(chandler)

        #expect(opened == [vault, .contact(chandler), .timeline(chandler)])
        #expect(opened.openingTimeline(chandler) == opened)
    }

    @Test func `each tab request is a new one, even for the same tab`() {
        #expect(VaultTabRequest(tab: .people, serial: 1) != VaultTabRequest(tab: .people, serial: 2))
    }

    @Test func `a note tapped twice opens once, and going back to the vault drops it`() {
        let vault = VaultsDestination.vault(VaultDestination(id: "personal", tab: .knowledge))
        let note = NoteDestination(vaultID: "personal", noteID: "paint", title: "Paint colours")

        let opened = [vault].opening(note)

        #expect(opened == [vault, .note(note)])
        #expect(opened.opening(note) == opened)
        #expect(opened.backToVault() == [vault])
    }
}
