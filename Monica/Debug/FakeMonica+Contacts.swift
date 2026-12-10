// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

#if DEBUG
    import Foundation

    /// The contacts of the fake Monica's vaults: what `GET /api/v1/vaults/{v}/contacts` answers, as
    /// `resources/docs/api/06-contacts.php` describes it, for the dashboard and the People list. A
    /// vault's contacts are its `Dashboard.contacts`. See
    /// `specs/007-contacts-list/contracts/monica-api.md`.
    extension FakeMonica {
        /// A contact of a vault, as the contacts list gives it.
        struct Contact: Sendable {
            var id: String
            var name: String
            var nickname: String?
            var isFavourite = false
            var isPartial = false
            var isMe = false
            /// Unix seconds; nil when never viewed.
            var lastConsultedAt: TimeInterval?
            /// Unix seconds of the day they last spoke; nil when never.
            var lastInteractionAt: TimeInterval?
            /// The vault's list columns for this person, as `(source, values)`.
            var columns: [(source: String, values: [String])] = []
            /// The photo's bytes; nil without a photo.
            var photo: Data?
            var isArchived = false
            /// What the search looks in besides the name, as `(label, text)`: a field's value, or
            /// with no text a link or a sensitive value (`specs/008-contact-search`).
            var searchable: [(label: String, text: String?)] = []
        }

        /// The design's people (`People.dc.html`): 25, three favourites, three partial, the person's
        /// own contact. An email column holds the second line for most.
        static let peopleOfTheDesign: [Contact] = {
            let day: TimeInterval = 86400
            let now: TimeInterval = 1_796_169_600 // 2026-12-02
            func person(
                _ name: String, _ detail: String?, daysAgo: Int?,
                favourite: Bool = false, partial: Bool = false, isMe: Bool = false, nickname: String? = nil
            ) -> Contact {
                let id = name.lowercased().filter(\.isLetter)
                return Contact(
                    id: id, name: name, nickname: nickname, isFavourite: favourite, isPartial: partial, isMe: isMe,
                    lastInteractionAt: daysAgo.map { now - TimeInterval($0) * day },
                    columns: [("email", detail.map { [$0] } ?? []), ("last-spoke", [])]
                )
            }
            return [
                person("Ben Geller", "ben@geller.com", daysAgo: 60),
                person("Carol Willick", "carol@willick.com", daysAgo: 150),
                person("Chandler Bing", "chandler@bing.com", daysAgo: 1, nickname: "Chan"),
                person("Charles Bing", "Chandler's father", daysAgo: nil, partial: true),
                person("Emma Geller Green", nil, daysAgo: 21),
                person("Erica Bing", "erica@bing.com", daysAgo: 14),
                person("Estelle Leonard", "Joey's agent", daysAgo: nil, partial: true),
                person("Frank Buffay Jr.", "frank@buffay.com", daysAgo: 28),
                person("Gunther", "gunther@centralperk.com", daysAgo: 14),
                person("Helena Bing", nil, daysAgo: 21),
                person("Jack Geller", "jack@geller.com", daysAgo: 30),
                person("Janice Litman", "janice@litman.com", daysAgo: 21),
                person("Joey Tribbiani", "joey@tribbiani.com", daysAgo: 14),
                person("Judy Geller", "judy@geller.com", daysAgo: 28, favourite: true),
                person("Mike Hannigan", "mike@hannigan.com", daysAgo: 60),
                person("Monica Geller", "monica@geller.com", daysAgo: 28),
                person("Mr. Heckles", "Neighbour", daysAgo: nil, partial: true),
                person("Nora Bing", "nora@bing.com", daysAgo: 0),
                person("Phoebe Buffay", "phoebe@buffay.com", daysAgo: 4, favourite: true),
                person("Rachel Green", "rachel@green.com", daysAgo: 14, favourite: true),
                person("Regis Freyd", nil, daysAgo: nil, isMe: true),
                person("Richard Burke", "richard@burke.com", daysAgo: 210),
                person("Ross Geller", "ross@geller.com", daysAgo: 30),
                person("Susan Bunch", "susan@bunch.com", daysAgo: 3),
                person("Ursula Buffay", "ursula@buffay.com", daysAgo: 365),
            ]
        }()

        /// `count` people named "Person 001"…, none favourite nor partial, enough for several pages.
        static func manyPeople(_ count: Int) -> [Contact] {
            (1 ... max(count, 1)).map { Contact(id: "p\($0)", name: String(format: "Person %03d", $0)) }
        }

        /// `GET …/contacts`, with the grouping (`filter`), search (`query`), order (`sort`,
        /// `direction`) and page asked.
        func contacts(_ contacts: [Contact], query: (String) -> String?, vault: String, settings: Settings) -> Answer {
            var contacts = switch query("filter") ?? "all" {
            case "favourites": contacts.filter { $0.isFavourite && !$0.isPartial }
            case "names-only": contacts.filter(\.isPartial)
            default: contacts.filter { !$0.isPartial }
            }
            if let text = query("query"), !text.isEmpty {
                let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
                contacts = contacts.filter { $0.name.range(of: text, options: options) != nil || $0.nickname?.range(
                    of: text,
                    options: .caseInsensitive
                ) != nil }
            }
            switch query("sort") ?? "name" {
            case "name":
                contacts.sort { $0.name < $1.name }
            case "last-viewed":
                if settings.refusesLastViewed {
                    return Self.invalidSort
                }
                // Never viewed last, whichever the direction.
                let viewed = contacts.filter { $0.lastConsultedAt != nil }.sorted { ($0.lastConsultedAt ?? 0) < ($1.lastConsultedAt ?? 0) }
                contacts = (query("direction") == "desc" ? viewed.reversed() : viewed) + contacts.filter { $0.lastConsultedAt == nil }
            default:
                return Self.invalidSort
            }
            let perPage = min(max(query("per_page").flatMap(Int.init) ?? 25, 1), 100)
            let page = max(query("page").flatMap(Int.init) ?? 1, 1)
            return Self.page(contacts.map { Self.json($0, vault: vault, base: base) }, perPage: perPage, page: page)
        }

        private static let invalidSort = Answer.json(
            422, #"{"message":"The selected sort is invalid.","errors":{"sort":["The selected sort is invalid."]}}"#
        )

        private static func json(_ contact: Contact, vault: String, base: String) -> String {
            let file = "f-\(contact.id)"
            let avatar = contact.photo == nil ? "null" : #"{"id":"\#(file)","url":"\#(base)/vaults/\#(vault)/files/\#(file)"}"#
            let consulted = contact.lastConsultedAt.map { String(Int($0)) } ?? "null"
            let interaction = contact.lastInteractionAt.map { String(Int($0)) } ?? "null"
            let nickname = contact.nickname.map(text) ?? "null"
            let columns = contact.columns.map { column in
                let values = column.values.map(text).joined(separator: ",")
                return #"{"source":"\#(column.source)","section":null,"field_key":null,"values":[\#(values)]}"#
            }.joined(separator: ",")
            return """
            {"type":"contact","id":"\(contact.id)","attributes":{"name":\(text(contact.name)),"nickname":\(nickname),\
            "avatar":\(avatar),"is_favourite":\(contact.isFavourite),"is_partial":\(contact.isPartial),"is_me":\(contact.isMe),\
            "last_consulted_at":\(consulted),"last_interaction_at":\(interaction),"updated_at":1796000000},\
            "columns":[\(columns)]}
            """
        }
    }
#endif
