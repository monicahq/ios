import Foundation
@testable import Monica
import Testing

struct RelativeTimeTests {
    struct Case: Sendable {
        let language: String
        let age: TimeInterval
        let text: String
    }

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test(arguments: [
        Case(language: "en", age: 5 * 60, text: "5 minutes ago"),
        Case(language: "en", age: 2 * 3600, text: "2 hours ago"),
        Case(language: "en", age: 24 * 3600, text: "yesterday"),
        Case(language: "en", age: 3 * 24 * 3600, text: "3 days ago"),
        Case(language: "fr", age: 2 * 3600, text: "il y a 2 heures"),
        Case(language: "fr", age: 24 * 3600, text: "hier"),
        Case(language: "fr", age: 3 * 24 * 3600, text: "il y a 3 jours"),
    ])
    func `says how long ago, in the person's language`(example: Case) {
        let shown = relativeTime(now.addingTimeInterval(-example.age), now: now, locale: Locale(identifier: example.language))

        #expect(shown == example.text)
    }

    @Test(arguments: [0, 30, -3600] as [TimeInterval])
    func `under a minute ago, or in the future, is now`(age: TimeInterval) {
        let date = now.addingTimeInterval(-age)

        #expect(relativeTime(date, now: now, locale: Locale(identifier: "en")) == "now")
        #expect(relativeTime(date, now: now, locale: Locale(identifier: "fr")) == "maintenant")
    }

    @Test func `the app's texts in the person's language, English otherwise`() {
        #expect(localizedBundle(for: Locale(identifier: "fr"))
            .localizedString(forKey: "stale_notice_gone", value: nil, table: nil) == "À jour.")
        #expect(localizedBundle(for: Locale(identifier: "ja"))
            .localizedString(forKey: "stale_notice_gone", value: nil, table: nil) == "Up to date.")
    }
}
