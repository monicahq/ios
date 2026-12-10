// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

#if DEBUG
    import Foundation

    /// The vault search of the fake Monica: what `GET /api/v1/vaults/{v}/search` answers for the
    /// People group, as `resources/docs/api/21-search.php` describes it. A vault's people are its
    /// `Dashboard.contacts`. See `specs/008-contact-search/contracts/monica-api.md`.
    extension FakeMonica {
        /// The vaults' people for searching, for `threeVaults`: in `work`, Dwight (employer Schrute
        /// Farms, a brother linked) and 30 people named "Farmer 01"…; in `family`, Pam.
        static let searchDashboards: [String: Dashboard] = [
            "work": Dashboard(contacts: [
                Contact(
                    id: "dwight", name: "Dwight Schrute",
                    columns: [("email", ["dwight@schrutefarms.com"])],
                    searchable: [("Employer", "Schrute Farms"), ("Brother", nil)]
                ),
                Contact(id: "creed", name: "Creed Bratton", isArchived: true, searchable: [("Hobby", "Farming mung beans")]),
            ] + (1 ... 30).map { Contact(id: "farmer\($0)", name: String(format: "Farmer %02d", $0)) }),
            "family": Dashboard(contacts: [
                Contact(id: "pam", name: "Pam Beesly", columns: [("email", ["pam@beesly.com"])]),
            ]),
        ]

        func search(_ request: Request, vault: String, settings: Settings) -> Answer {
            guard settings.vaults.contains(where: { $0.id == vault }), !settings.goneVaultIDs.contains(vault) else {
                return .json(404, #"{"message":"Not found."}"#)
            }
            if settings.searchUnavailable {
                return .json(503, #"{"message":"Search is unavailable right now"}"#)
            }
            let items = URLComponents(url: request.url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            func value(_ name: String) -> String? {
                items.first { $0.name == name }?.value
            }
            let query = value("query") ?? ""
            guard query.filter({ $0.isLetter || $0.isNumber }).count >= 2 else {
                return .json(422, #"{"message":"The query field must be at least 2 characters.","errors":{"query":["Too short."]}}"#)
            }
            let words = query.split(whereSeparator: \.isWhitespace).map(String.init)
            let vaults = value("scope") == "account" ? settings.vaults.filter { !settings.goneVaultIDs.contains($0.id) }
                : settings.vaults.filter { $0.id == vault }
            var found: [String] = []
            for searched in vaults {
                for contact in settings.dashboards[searched.id]?.contacts ?? [] {
                    if let matched = Self.match(contact, words: words) {
                        found.append(Self.json(contact, vault: searched, matched: matched))
                    }
                }
            }
            let perPage = min(max(value("per_page").flatMap(Int.init) ?? 25, 1), 100)
            let page = max(value("page").flatMap(Int.init) ?? 1, 1)
            guard !found.isEmpty else {
                return .json(200, #"{"data":[],"meta":{"query":\#(Self.text(query)),"scope":"vault"}}"#)
            }
            let results = found.dropFirst((page - 1) * perPage).prefix(perPage).joined(separator: ",")
            let next = page * perPage < found.count ? String(page + 1) : "null"
            return .json(200, """
            {"data":[{"group":"people","label":"People","total":\(found.count),"next_page":\(next),"results":[\(results)]}],\
            "meta":{"query":\(Self.text(query)),"scope":"\(value("scope") ?? "vault")"}}
            """)
        }

        /// How a contact matches: `.some(nil)` through its name, `.some(field)` through a field,
        /// nil when some word is found nowhere.
        private static func match(_ contact: Contact, words: [String]) -> (label: String, text: String?)?? {
            let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
            func holds(_ text: String) -> Bool {
                words.allSatisfy { text.range(of: $0, options: options) != nil }
            }
            if holds(contact.name) {
                return .some(nil)
            }
            if let field = contact.searchable.first(where: { holds($0.text ?? $0.label) }) {
                return .some(field)
            }
            return nil
        }

        private static func json(_ contact: Contact, vault: Vault, matched: (label: String, text: String?)?) -> String {
            let matchedJSON = matched.map { #"{"label":\#(text($0.label)),"excerpt":\#($0.text.map(text) ?? "null")}"# } ?? "null"
            return """
            {"type":"contact","id":"\(contact.id)","name":\(text(contact.name)),\
            "vault":{"id":"\(vault.id)","name":\(text(vault.name))},"archived":\(contact.isArchived),"date":null,\
            "matched":\(matchedJSON),"links":{}}
            """
        }
    }
#endif
