// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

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
            /// The life events dated today or later, nearest first.
            var upcomingLifeEvents: [String] = []
            /// What `GET …/contacts/{c}/files/{f}/content` answers, by file id.
            var files: [String: FileContent] = [:]
        }

        /// The bytes of a contact's file and their type.
        struct FileContent: Sendable {
            let data: Data
            let contentType: String
        }

        /// A 1×1 PNG and a minimal PDF, for the files of the design's contact.
        static let tinyPNG =
            Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==") ??
            Data()
        static let tinyPDF = Data("%PDF-1.4\n%%EOF\n".utf8)

        /// The contact page routes the fake can be told to fail.
        enum ContactRoute: String, Sendable {
            case contact, pages, reminderDates = "reminder-occurrences", reminders, relationships
            case relationshipTypes = "relationship-types", groups, lifeEvents = "life-events", files
            /// `GET …/life-event-slices?contact={c}`.
            case lifeEventSlices = "life-event-slices"
            /// `PUT …/contacts/{c}/favourite`.
            case favourite
            /// `PUT …/contacts/{c}/name`.
            case name
            /// `DELETE …/contacts/{c}`.
            case delete
            /// `PUT …/contacts/{c}/sections/{s}`.
            case section
            /// `GET /api/v1/countries`.
            case countries
        }

        /// The relationship types of every account (`resources/docs/api/17-relationship-types.php`).
        static let relationshipTypes = [
            #"{"type":"relationship_type","id":"t-parent","attributes":{"name":"Parent","system_behavior":"genealogy_parentage"}}"#,
            #"{"type":"relationship_type","id":"t-partner","attributes":{"name":"Partner","system_behavior":"romantic"}}"#,
            #"{"type":"relationship_type","id":"t-friend","attributes":{"name":"Friend","system_behavior":null}}"#,
        ]

        /// The design's two contacts: Chandler Bing, with everything, and Ross Geller, with a page.
        static let sheetsOfTheDesign: [String: ContactSheet] = ["chandlerbing": chandler, "rossgeller": ross]

        // MARK: Routes

        /// A contact page route, answered here; nil for any other route. `route` is what follows
        /// `/api/v1/vaults`.
        func contactPage(_ request: Request, route: String, settings: Settings) -> Answer? {
            let items = URLComponents(url: request.url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            func value(_ name: String) -> String? {
                items.first { $0.name == name }?.value
            }
            guard request.method == "GET", let asked = Self.contactRoute(route, contact: value("contact"), slice: value("slice")) else {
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
            if let fileID = asked.fileID {
                guard let file = sheet.files[fileID] else { return Self.notFound }
                return .data(200, file.data, contentType: file.contentType)
            }
            let perPage = min(max(value("per_page").flatMap(Int.init) ?? 25, 1), 100)
            let page = max(value("page").flatMap(Int.init) ?? 1, 1)
            // The addresses of files are the instance's own: written with the fake's host.
            let api = request.url.absoluteString.components(separatedBy: "/api/v1/vaults").first.map { $0 + "/api/v1" } ?? ""
            return Self.answer(asked, sheet: sheet, groupsOff: settings.groupsOff, perPage: perPage, page: page)
                .map { answer in
                    guard case let .json(status, body) = answer else { return answer }
                    return .json(status, body.replacingOccurrences(of: Self.apiPlaceholder, with: api))
                }
        }

        /// `PUT /api/v1/vaults/{v}/contacts/{c}/favourite` (`resources/docs/api/06-contacts.php`); nil for
        /// any other route. Writes the state sent into the contact's sheet and into the vault's people,
        /// so the contact, the list and its Favourites filter answer it afterwards. See
        /// `specs/012-contact-favorite/contracts/monica-api.md`.
        func favourite(_ request: Request, route: String) -> Answer? {
            let parts = route.split(separator: "/").map(String.init)
            guard request.method == "PUT", parts.count == 4, parts[1] == "contacts", parts[3] == "favourite" else { return nil }
            guard request.headers["Authorization"]?.hasPrefix("Bearer ") == true else {
                return .json(401, #"{"message":"Unauthenticated."}"#)
            }
            let (vault, contact) = (parts[0], parts[2])
            return state.withLock { state in
                guard state.settings.vaults.contains(where: { $0.id == vault }), !state.settings.goneVaultIDs.contains(vault),
                      var sheet = state.settings.contactSheets[contact]
                else { return Self.notFound }
                if state.settings.failingContactRoutes.contains(.favourite) {
                    return .failure(.notConnectedToInternet)
                }
                guard let body = try? JSONDecoder().decode(FavouriteBody.self, from: request.body) else {
                    return .json(
                        422,
                        #"{"message":"The favourite field must be true or false.","errors":{"favourite":["Not a boolean."]}}"#
                    )
                }
                for old in [#""is_favourite":true"#, #""is_favourite":false"#] {
                    sheet.contact = sheet.contact.replacingOccurrences(of: old, with: #""is_favourite":\#(body.favourite)"#)
                }
                state.settings.contactSheets[contact] = sheet
                if let index = state.settings.dashboards[vault]?.contacts.firstIndex(where: { $0.id == contact }) {
                    state.settings.dashboards[vault]?.contacts[index].isFavourite = body.favourite
                }
                return .json(200, #"{"data":\#(sheet.contact)}"#)
            }
        }

        private struct FavouriteBody: Decodable {
            let favourite: Bool
        }

        /// The vault, contact and route a path asks for.
        private struct AskedRoute {
            let vault: String
            let contact: String
            let kind: ContactRoute
            /// For `files/{f}/content`, the file asked.
            var fileID: String?
            /// For `life-events`, the `slice` asked.
            var slice: String?
        }

        /// Stands for the API's address in the answers kept here, replaced by the fake's own.
        static let apiPlaceholder = "{api}"

        /// What a path asks for; nil for a path that is not a contact page's.
        private static func contactRoute(_ route: String, contact query: String?, slice: String?) -> AskedRoute? {
            let parts = route.split(separator: "/").map(String.init)
            if parts.count == 2, parts[1] == "life-events", let query {
                return AskedRoute(vault: parts[0], contact: query, kind: .lifeEvents, slice: slice)
            }
            if parts.count == 2, parts[1] == "life-event-slices", let query {
                return AskedRoute(vault: parts[0], contact: query, kind: .lifeEventSlices)
            }
            guard parts.count >= 3, parts[1] == "contacts" else { return nil }
            if parts.count == 3 {
                return AskedRoute(vault: parts[0], contact: parts[2], kind: .contact)
            }
            if parts.count == 6, parts[3] == "files", parts[5] == "content" {
                return AskedRoute(vault: parts[0], contact: parts[2], kind: .files, fileID: parts[4])
            }
            guard parts.count == 4, let kind = ContactRoute(rawValue: parts[3]) else { return nil }
            return AskedRoute(vault: parts[0], contact: parts[2], kind: kind)
        }

        private static func answer(_ asked: AskedRoute, sheet: ContactSheet, groupsOff: Bool, perPage: Int, page: Int) -> Answer? {
            let rows: [String]
            switch asked.kind {
            case .contact: return .json(200, #"{"data":\#(sheet.contact)}"#)
            case .pages: return .json(200, #"{"data":\#(sheet.pages)}"#)
            case .groups: return groupsOff ? notFound : .json(200, #"{"data":[\#(sheet.groups.joined(separator: ","))]}"#)
            case .relationshipTypes, .files, .favourite, .name, .delete, .section, .countries: return nil
            case .reminderDates: rows = sheet.reminderDates
            case .reminders: rows = sheet.reminders
            case .relationships: rows = sheet.relationships
            case .lifeEvents: rows = asked.slice == "upcoming" ? sheet.upcomingLifeEvents : sheet.lifeEvents
            case .lifeEventSlices: return lifeEventSlices(sheet)
            }
            return Self.page(rows, perPage: perPage, page: page)
        }

        /// The counts of `GET …/life-event-slices?contact={c}`: upcoming, past, then each year of the
        /// past, newest first, read from `happened_on`. `total` is the contact's count too: the fake
        /// has no vault beyond its contacts' sheets.
        private static func lifeEventSlices(_ sheet: ContactSheet) -> Answer {
            func slice(_ name: String, _ count: Int) -> String {
                #"{"slice":"\#(name)","count":\#(count),"total":\#(count)}"#
            }
            var years: [String: Int] = [:]
            for event in sheet.lifeEvents {
                if let range = event.range(of: #""happened_on":""#) {
                    years[String(event[range.upperBound...].prefix(4)), default: 0] += 1
                }
            }
            var slices = [slice("upcoming", sheet.upcomingLifeEvents.count)]
            if !sheet.lifeEvents.isEmpty {
                slices.append(slice("past", sheet.lifeEvents.count))
            }
            slices += years.keys.sorted(by: >).map { slice($0, years[$0] ?? 0) }
            let total = sheet.lifeEvents.count + sheet.upcomingLifeEvents.count
            return .json(200, #"{"data":[\#(slices.joined(separator: ","))],"meta":{"total":\#(total),"today":"2026-12-07"}}"#)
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

        static let notFound = Answer.json(404, #"{"message":"Not found."}"#)

        // MARK: JSON

        /// A contact as `GET …/contacts/{c}` writes it. The name's parts are its first word and the
        /// rest, written once as the display way of writing the name.
        static func contactJSON(
            id: String, name: String, favourite: Bool = false, partial: Bool = false, archived: Bool = false,
            isMe: Bool = false, age: Int? = nil, template: String? = nil, lastInteraction: Int? = nil, photo: Bool = false,
            nickname: String? = nil
        ) -> String {
            let avatar = photo ? #"{"id":"f-\#(id)","url":"https://example.test/files/f-\#(id)"}"# : "null"
            let words = name.split(separator: " ", maxSplits: 1).map(String.init)
            let first = words.first.map(text) ?? "null"
            let last = words.count > 1 ? text(words[1]) : "null"
            let representation = """
            {"id":"n-\(id)","kind":"written","language":null,"script":null,"phonetic_system":null,\
            "formatted_name":null,"prefix":null,"given_name":\(first),"additional_name":null,"family_name":\(last),\
            "suffix":null,"name_order":null,"position":1,"is_display":true}
            """
            return """
            {"type":"contact","id":"\(id)","attributes":{"name":\(text(name)),"avatar":\(avatar),\
            "prefix":null,"first_name":\(first),"middle_name":null,"last_name":\(last),"suffix":null,\
            "name_order":null,"nickname":\(nickname.map(text) ?? "null"),"maiden_name":null,\
            "name_representations":[\(representation)],"structure_version_id":41,\
            "is_favourite":\(favourite),"is_partial":\(partial),"is_archived":\(archived),"is_me":\(isMe),\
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
            _ id: String, _ label: String, type: String, value: String? = nil, input: String? = nil, hidden: Bool = false,
            storesValue: Bool = true, help: String? = nil, choices: [String]? = nil, lines: [String]? = nil,
            reminder: String? = nil, record: String? = nil, file: String? = nil, valueLabel: String? = nil, unlabelled: String? = nil,
            required: Bool = false, rawInput: String? = nil, offer: String? = nil, reminderInput: String? = nil
        ) -> String {
            let inputJSON = rawInput ?? input.map { #"{"value":\#(text($0)),"label_id":null}"# } ?? "null"
            func list(_ items: [String]?) -> String {
                items.map { "[" + $0.map(text).joined(separator: ",") + "]" } ?? "null"
            }
            return """
            {"id":"\(id)","key":"\(id)","label":\(text(label)),"type":"\(type)","is_required":\(required),\
            "offer":\(offer ?? "null"),"reminder_input":\(reminderInput ?? "null"),\
            "is_sensitive":\(hidden),"is_hidden":\(hidden),"stores_value":\(storesValue),"help_text":\(help.map(text) ?? "null"),\
            "value":\(value.map(text) ?? "null"),"input":\(inputJSON),"choices":\(list(choices)),\
            "address_lines":\(list(lines)),"reminder":\(reminder.map(text) ?? "null"),"record":\(record ?? "null"),\
            "file":\(file ?? "null"),"rows":null,"value_label":\(valueLabel.map(text) ?? "null"),\
            "unlabelled_value":\(unlabelled.map(text) ?? "null")}
            """
        }

        /// What a relation field points to, as `record` in the pages answer.
        static func record(
            _ type: String, _ id: String, _ name: String, initials: String? = nil, colour: String? = nil, entityType: String? = nil
        ) -> String {
            """
            {"type":"\(type)","id":"\(id)","name":\(text(name)),"initials":\(initials.map(text) ?? "null"),\
            "avatar_colour":\(colour.map(text) ?? "null"),"is_partial":\(type == "contact" ? "false" : "null"),\
            "entity_type":\(entityType.map(text) ?? "null")}
            """
        }

        /// A file of the contact "chandlerbing" in vault "personal", served by the content route.
        static func file(_ id: String, _ name: String, _ mimeType: String, _ size: Int) -> String {
            """
            {"id":"\(id)","name":\(text(name)),"url":"https://example.test/files/\(id)","mime_type":"\(mimeType)",\
            "size":\(size),"content":"\(apiPlaceholder)/vaults/personal/contacts/chandlerbing/files/\(id)/content"}
            """
        }

        static func repeater(_ id: String, _ label: String, rows: [[String]], offer: String? = nil) -> String {
            let rowsJSON = rows.enumerated().map { index, fields in
                #"{"id":\#(70 + index),"position":\#(index + 1),"fields":[\#(fields.joined(separator: ","))]}"#
            }.joined(separator: ",")
            return """
            {"id":"\(id)","key":"\(id)","label":\(text(label)),"type":"repeater","is_required":false,\
            "is_sensitive":false,"is_hidden":false,"value":null,"input":null,"file":null,"offer":\(offer ?? "null"),\
            "rows":[\(rowsJSON)]}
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

        /// One side of a relationship; `photo` is nil for an instance that does not send the photo yet.
        static func side(_ id: String, _ name: String, partial: Bool = false, role: String?, photo: Bool? = nil) -> String {
            let avatar = photo.map { hasPhoto in
                hasPhoto ? #","avatar_colour":"#3f5fd0","avatar":{"id":"photo-\#(id)","url":"https://monica.test/files/photo-\#(id)"}"#
                    : #","avatar_colour":"#3f5fd0","avatar":null"#
            } ?? ""
            return #"{"id":"\#(id)","slug":"\#(id)","name":\#(text(name)),"is_partial":\#(partial),"role":\#(role.map(text) ?? "null")\#(avatar)}"#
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
            location: String? = nil, narrative: String? = nil, participants: [String] = [],
            contact: (id: String, name: String) = ("chandlerbing", "Chandler Bing")
        ) -> String {
            let people = ([(contact.id, contact.name)] + participants.map { ($0.lowercased().filter(\.isLetter), $0) })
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
