#if DEBUG
    import Foundation

    /// The contacts' pages of the fake Monica: what `GET /api/v1/vaults/{v}/contacts/{c}`, its
    /// `pages`, `reminder-occurrences`, `reminders`, `relationships` and `groups`,
    /// `GET /api/v1/vaults/{v}/life-events?contact={c}` and `GET /api/v1/relationship-types` answer,
    /// as `resources/docs/api` describes them. See `specs/009-contact-view/contracts/monica-api.md`.
    extension FakeMonica {
        /// What one contact's page holds, each answer's items written as the API writes them.
        struct ContactSheet: Sendable {
            /// The `data` object of the contact.
            var contact: String
            /// The `data` object of the pages.
            var pages: String
            var reminderDates: [String] = []
            var reminders: [String] = []
            var relationships: [String] = []
            var groups: [String] = []
            /// The past life events, newest first.
            var lifeEvents: [String] = []
        }

        /// The contact page routes the fake can be told to fail.
        enum ContactRoute: String, Sendable {
            case contact, pages, reminderDates = "reminder-occurrences", reminders, relationships
            case relationshipTypes = "relationship-types", groups, lifeEvents = "life-events"
        }

        /// The relationship types of every account (`resources/docs/api/17-relationship-types.php`).
        static let relationshipTypes = [
            #"{"type":"relationship_type","id":"t-parent","attributes":{"name":"Parent","system_behavior":"genealogy_parentage"}}"#,
            #"{"type":"relationship_type","id":"t-partner","attributes":{"name":"Partner","system_behavior":"romantic"}}"#,
            #"{"type":"relationship_type","id":"t-friend","attributes":{"name":"Friend","system_behavior":null}}"#,
        ]

        /// The design's two contacts: Chandler Bing, with everything, and Ross Geller, with a page.
        static let sheetsOfTheDesign: [String: ContactSheet] = ["chandlerbing": chandler, "rossgeller": ross]

        static let chandler = ContactSheet(
            contact: contactJSON(
                id: "chandlerbing", name: "Chandler Bing", favourite: true, age: 58,
                template: "Basic contact", lastInteraction: 1_291_161_600, photo: true
            ),
            pages: pagesJSON([
                page("p-general", "General", sections: [
                    section("s-basics", "Basics", fields: [
                        field("f-nickname", "Nickname", type: "text", value: "Chan"),
                        field("f-birthday", "Birthday", type: "date", value: "April 8, 1968"),
                        field("f-job", "Job", type: "text", value: nil),
                        field("f-notes", "Notes", type: "textarea", hidden: true),
                    ]),
                ]),
                page("p-connect", "Ways to connect", sections: [
                    section("s-reach", "Ways to reach", fields: [
                        repeater("f-phones", "Phone numbers", rows: [
                            [field("f-number-1", "Number", type: "phone", value: "+1 212 555 0100 (Mobile)", input: "+1 212 555 0100")],
                            [field("f-number-2", "Number", type: "phone", value: "+1 212 555 0199 (Work)", input: "+1 212 555 0199")],
                        ]),
                        field("f-email", "Email", type: "email", value: "chandler@bing.com", input: "chandler@bing.com"),
                        field("f-address", "Address", type: "address", value: "90 Bedford Street\nNew York, NY 10014"),
                        field("f-site", "Website", type: "url", value: "https://bing.example", input: "https://bing.example"),
                    ]),
                ]),
            ]),
            reminderDates: [
                reminderDate("o1", reminder: "r1", "Call about the flat", "2026-12-01", "overdue"),
                reminderDate("o2", reminder: "r2", "Birthday of Chandler Bing", "2026-12-05", "upcoming"),
                reminderDate("o3", reminder: "r3", "Squash with Ross", "2026-12-12", "upcoming"),
                reminderDate("o4", reminder: "r4", "Send the wedding photos", "2026-12-20", "upcoming"),
                reminderDate("o5", reminder: "r1", "Call about the flat", "2026-11-01", "overdue", answer: "remembered"),
                reminderDate("o6", reminder: "r1", "Call about the flat", "2026-10-01", "overdue", cancelled: "rule_changed"),
            ],
            reminders: [
                reminder("r1", cadence: "monthly", interval: 1),
                reminder("r2", cadence: "yearly", interval: 1),
                reminder("r3", cadence: "weekly", interval: 2),
                reminder("r4", cadence: "once", interval: 1),
            ],
            relationships: [
                relationship(
                    "l1",
                    type: "t-parent",
                    "Parent",
                    from: side("helenabing", "Helena Bing", role: "parent"),
                    to: side("chandlerbing", "Chandler Bing", role: "child")
                ),
                relationship(
                    "l2",
                    type: "t-parent",
                    "Parent",
                    from: side("norabing", "Nora Bing", partial: true, role: "parent"),
                    to: side("chandlerbing", "Chandler Bing", role: "child")
                ),
                relationship(
                    "l3",
                    type: "t-parent",
                    "Parent",
                    from: side("chandlerbing", "Chandler Bing", role: "parent"),
                    to: side("ericabing", "Erica Bing", role: "child")
                ),
                relationship(
                    "l4",
                    type: "t-parent",
                    "Parent",
                    from: side("chandlerbing", "Chandler Bing", role: "parent"),
                    to: side("jackbing", "Jack Bing", partial: true, role: "child")
                ),
                relationship(
                    "l5",
                    type: "t-partner",
                    "Partner",
                    from: side("chandlerbing", "Chandler Bing", role: "partner"),
                    to: side("monicageller", "Monica Geller", role: "partner")
                ),
                relationship(
                    "l6",
                    type: "t-partner",
                    "Partner",
                    status: "ended",
                    from: side("janicelitman", "Janice Litman", role: "partner"),
                    to: side("chandlerbing", "Chandler Bing", role: "partner")
                ),
                relationship(
                    "l7",
                    type: "t-friend",
                    "Friend",
                    from: side("chandlerbing", "Chandler Bing", role: nil),
                    to: side("joeytribbiani", "Joey Tribbiani", role: nil)
                ),
            ],
            groups: [
                membership("g1", "Central Perk regulars", joined: "1994-09-22"),
                membership("g2", "Bing family", joined: nil),
                membership("g3", "Tulsa office", joined: "2002-03-01", left: "2003-01-15"),
            ],
            lifeEvents: [
                lifeEvent(
                    "e1",
                    "The twins start kindergarten",
                    "2009-09-08",
                    location: "An elementary school, Westchester",
                    narrative: "Jack and Judy drove up to see them go in.",
                    participants: [
                        "Jack Geller",
                        "Erica Bing",
                        "Monica Geller",
                    ]
                ),
                lifeEvent("e2", "Moved to Westchester", "2009-05-01", precision: "month", participants: ["Monica Geller"]),
                lifeEvent("e3", "Adopted the twins", "2008-05-06", participants: ["Monica Geller", "Erica Bing"]),
                lifeEvent("e4", "Quit the job in advertising", "2008-01-15"),
                lifeEvent("e5", "Married Monica", "2006-05-17", location: "New York"),
                lifeEvent("e6", "Moved in with Monica", "2006-01-01", precision: "year"),
            ]
        )

        static let ross = ContactSheet(
            contact: contactJSON(id: "rossgeller", name: "Ross Geller", template: "Work contact"),
            pages: pagesJSON([
                page("p-work", "Work", sections: [
                    section("s-job", "Job", fields: [
                        field("f-company", "Company", type: "text", value: "Museum of Prehistoric History"),
                        field("f-phone", "Work phone", type: "phone", value: nil),
                    ]),
                ]),
            ])
        )

        /// A contact linked to `count` people, for paging.
        static func linkedToMany(_ count: Int) -> ContactSheet {
            ContactSheet(
                contact: contactJSON(id: "popular", name: "Popular Person"),
                pages: pagesJSON([]),
                relationships: (1 ... max(count, 1)).map { index in
                    relationship(
                        "m\(index)",
                        type: "t-friend",
                        "Friend",
                        from: side("popular", "Popular Person", role: nil),
                        to: side("friend\(index)", "Friend \(index)", role: nil)
                    )
                }
            )
        }

        // MARK: Routes

        /// A contact page route, answered here; nil for any other route. `route` is what follows
        /// `/api/v1/vaults`.
        func contactPage(_ request: Request, route: String, settings: Settings) -> Answer? {
            let items = URLComponents(url: request.url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            func value(_ name: String) -> String? {
                items.first { $0.name == name }?.value
            }
            guard request.method == "GET", let asked = Self.contactRoute(route, contact: value("contact")) else {
                return nil
            }
            guard request.headers["Authorization"]?.hasPrefix("Bearer ") == true else {
                return .json(401, #"{"message":"Unauthenticated."}"#)
            }
            guard settings.vaults.contains(where: { $0.id == asked.vault }), !settings.goneVaultIDs.contains(asked.vault),
                  let sheet = settings.contactSheets[asked.contact]
            else { return Self.notFound }
            if settings.failingContactRoutes.contains(asked.kind) {
                return .failure(.notConnectedToInternet)
            }
            let perPage = min(max(value("per_page").flatMap(Int.init) ?? 25, 1), 100)
            let page = max(value("page").flatMap(Int.init) ?? 1, 1)
            return Self.answer(asked.kind, sheet: sheet, groupsOff: settings.groupsOff, perPage: perPage, page: page)
        }

        /// The vault, contact and route a path asks for.
        private struct AskedRoute {
            let vault: String
            let contact: String
            let kind: ContactRoute
        }

        /// What a path asks for; nil for a path that is not a contact page's.
        private static func contactRoute(_ route: String, contact query: String?) -> AskedRoute? {
            let parts = route.split(separator: "/").map(String.init)
            if parts.count == 2, parts[1] == "life-events", let query {
                return AskedRoute(vault: parts[0], contact: query, kind: .lifeEvents)
            }
            guard parts.count >= 3, parts[1] == "contacts" else { return nil }
            if parts.count == 3 {
                return AskedRoute(vault: parts[0], contact: parts[2], kind: .contact)
            }
            guard parts.count == 4, let kind = ContactRoute(rawValue: parts[3]) else { return nil }
            return AskedRoute(vault: parts[0], contact: parts[2], kind: kind)
        }

        private static func answer(_ kind: ContactRoute, sheet: ContactSheet, groupsOff: Bool, perPage: Int, page: Int) -> Answer? {
            let rows: [String]
            switch kind {
            case .contact: return .json(200, #"{"data":\#(sheet.contact)}"#)
            case .pages: return .json(200, #"{"data":\#(sheet.pages)}"#)
            case .groups: return groupsOff ? notFound : .json(200, #"{"data":[\#(sheet.groups.joined(separator: ","))]}"#)
            case .relationshipTypes: return nil
            case .reminderDates: rows = sheet.reminderDates
            case .reminders: rows = sheet.reminders
            case .relationships: rows = sheet.relationships
            case .lifeEvents: rows = sheet.lifeEvents
            }
            return Self.page(rows, perPage: perPage, page: page)
        }

        /// `GET /api/v1/relationship-types`; nil for any other route.
        func relationshipTypes(_ request: Request, settings: Settings) -> Answer? {
            guard request.method == "GET", request.url.path().hasSuffix("/api/v1/relationship-types") else { return nil }
            guard request.headers["Authorization"]?.hasPrefix("Bearer ") == true else {
                return .json(401, #"{"message":"Unauthenticated."}"#)
            }
            if settings.failingContactRoutes.contains(.relationshipTypes) {
                return .failure(.notConnectedToInternet)
            }
            let items = URLComponents(url: request.url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            let perPage = min(max(items.first { $0.name == "per_page" }?.value.flatMap(Int.init) ?? 25, 1), 100)
            let page = max(items.first { $0.name == "page" }?.value.flatMap(Int.init) ?? 1, 1)
            return Self.page(Self.relationshipTypes, perPage: perPage, page: page)
        }

        private static let notFound = Answer.json(404, #"{"message":"Not found."}"#)

        // MARK: JSON

        static func contactJSON(
            id: String, name: String, favourite: Bool = false, partial: Bool = false, archived: Bool = false,
            age: Int? = nil, template: String? = nil, lastInteraction: Int? = nil, photo: Bool = false
        ) -> String {
            let avatar = photo ? #"{"id":"f-\#(id)","url":"https://example.test/files/f-\#(id)"}"# : "null"
            return """
            {"type":"contact","id":"\(id)","attributes":{"name":\(text(name)),"avatar":\(avatar),\
            "is_favourite":\(favourite),"is_partial":\(partial),"is_archived":\(archived),"is_me":false,\
            "age":\(age.map(String.init) ?? "null"),"template_name":\(template.map(text) ?? "null"),\
            "last_interaction_at":\(lastInteraction.map(String.init) ?? "null"),"updated_at":1796000000}}
            """
        }

        static func pagesJSON(_ pages: [String]) -> String {
            #"{"type":"contact_pages","id":"c","attributes":{"structure_version_id":41,"pages":[\#(pages.joined(separator: ","))]}}"#
        }

        static func page(_ id: String, _ label: String, sections: [String]) -> String {
            let key = label.lowercased().replacingOccurrences(of: " ", with: "_")
            return #"{"id":"\#(id)","key":"\#(key)","label":\#(text(label)),"position":1,"sections":[\#(sections.joined(separator: ","))]}"#
        }

        static func section(_ id: String, _ title: String, fields: [String]) -> String {
            #"{"id":"\#(id)","title":\#(text(title)),"position":1,"fields":[\#(fields.joined(separator: ","))]}"#
        }

        static func field(
            _ id: String, _ label: String, type: String, value: String? = nil, input: String? = nil, hidden: Bool = false
        ) -> String {
            let inputJSON = input.map { #"{"value":\#(text($0)),"label_id":null}"# } ?? "null"
            return """
            {"id":"\(id)","key":"\(id)","label":\(text(label)),"type":"\(type)","is_required":false,\
            "is_sensitive":\(hidden),"is_hidden":\(hidden),"value":\(value.map(text) ?? "null"),\
            "input":\(inputJSON),"file":null,"rows":null}
            """
        }

        static func repeater(_ id: String, _ label: String, rows: [[String]]) -> String {
            let rowsJSON = rows.enumerated().map { index, fields in
                #"{"id":\#(70 + index),"position":\#(index + 1),"fields":[\#(fields.joined(separator: ","))]}"#
            }.joined(separator: ",")
            return """
            {"id":"\(id)","key":"\(id)","label":\(text(label)),"type":"repeater","is_required":false,\
            "is_sensitive":false,"is_hidden":false,"value":null,"input":null,"file":null,"rows":[\(rowsJSON)]}
            """
        }

        static func reminderDate(
            _ id: String, reminder: String, _ name: String, _ date: String, _ category: String,
            answer: String? = nil, cancelled: String? = nil
        ) -> String {
            """
            {"type":"reminder_occurrence","id":"\(id)","attributes":{"reminder":"\(reminder)","name":\(text(name)),\
            "date":"\(date)","category":"\(category)","answer":\(answer.map(text) ?? "null"),\
            "cancelled_reason":\(cancelled.map(text) ?? "null")}}
            """
        }

        static func reminder(_ id: String, cadence: String, interval: Int) -> String {
            #"{"type":"reminder","id":"\#(id)","attributes":{"cadence":"\#(cadence)","interval":\#(interval)}}"#
        }

        static func side(_ id: String, _ name: String, partial: Bool = false, role: String?) -> String {
            #"{"id":"\#(id)","slug":"\#(id)","name":\#(text(name)),"is_partial":\#(partial),"role":\#(role.map(text) ?? "null")}"#
        }

        static func relationship(
            _ id: String,
            type: String,
            _ typeName: String,
            status: String = "current",
            from contactA: String,
            to contactB: String
        ) -> String {
            """
            {"type":"relationship","id":"\(id)","attributes":{"relationship_type":{"id":"\(type)","name":\(text(typeName)),\
            "is_symmetric":false},"contact_a":\(contactA),"contact_b":\(contactB),"status":"\(status)"}}
            """
        }

        static func membership(_ id: String, _ group: String, joined: String?, left: String? = nil) -> String {
            """
            {"type":"group_membership","id":"\(id)","attributes":{"group":{"id":"g-\(id)","name":\(text(group))},\
            "joined_on":\(joined.map(text) ?? "null"),"left_on":\(left.map(text) ?? "null"),"is_current":\(left == nil)}}
            """
        }

        static func lifeEvent(
            _ id: String, _ name: String, _ day: String, precision: String = "day",
            location: String? = nil, narrative: String? = nil, participants: [String] = []
        ) -> String {
            let people = ([("chandlerbing", "Chandler Bing")] + participants.map { ($0.lowercased().filter(\.isLetter), $0) })
                .enumerated()
                .map { index, person in #"{"id":"\#(person.0)","name":\#(text(person.1)),"position":\#(index)}"# }
                .joined(separator: ",")
            return """
            {"type":"life_event","id":"\(id)","attributes":{"name":\(text(name)),"happened_on":"\(day)",\
            "date_precision":"\(precision)","location":\(location.map(text) ?? "null"),\
            "narrative":\(narrative.map(text) ?? "null"),"participants":[\(people)]}}
            """
        }
    }
#endif
