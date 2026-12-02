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
}
