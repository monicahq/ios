@testable import Monica
import Testing

struct SettingsItemTests {
    @Test func `the menu lists the web's settings, in its order`() {
        #expect(SettingsGroup.all.map(\.id) == ["you", "contacts", "possessions", "account"])
        #expect(SettingsGroup.all.flatMap(\.items).count == 17)
        #expect(SettingsGroup.all.first?.items.first?.id == "profile")
    }

    @Test func `only Profile opens a page for now`() {
        let available = SettingsGroup.all.flatMap(\.items).filter(\.isAvailable)

        #expect(available.map(\.id) == ["profile"])
        #expect(available.first?.page == .profile)
    }

    @Test func `every item has its own id`() {
        let ids = SettingsGroup.all.flatMap(\.items).map(\.id)

        #expect(Set(ids).count == ids.count)
    }
}
