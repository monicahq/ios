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

    @Test func `each tab request is a new one, even for the same tab`() {
        #expect(VaultTabRequest(tab: .people, serial: 1) != VaultTabRequest(tab: .people, serial: 2))
    }
}
