// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

#if DEBUG
    import Foundation

    /// What the fake Monica answers to the section editor: saving a section and listing countries,
    /// as `resources/docs/api/06-contacts.php` and `11-templates.php` describe them. A saved value is
    /// written into the contact's pages, so the page reads it afterwards. See
    /// `specs/016-contact-section-edit/contracts/monica-api.md`.
    extension FakeMonica {
        /// The countries of every account: one favourite, listed again among all.
        static let countries = [
            #"{"code":"US","name":"United States","favourite_id":12}"#,
            #"{"code":"FR","name":"France","favourite_id":null}"#,
            #"{"code":"GB","name":"United Kingdom","favourite_id":null}"#,
            #"{"code":"US","name":"United States","favourite_id":12}"#,
        ]

        /// Joey Tribbiani, whose page holds one field of each type a section can edit, with what each
        /// accepts. See `specs/016-contact-section-edit/quickstart.md`.
        static let joey = ContactSheet(
            contact: contactJSON(id: "joeytribbiani", name: "Joey Tribbiani"),
            pages: pagesJSON([
                page("p-general", "General", sections: [
                    section("s-basics", "Basics", fields: [
                        field("f-nickname", "Nickname", type: "text", value: "Joe", input: "Joe", offer: offer()),
                        field("f-job", "Job", type: "text", value: "Actor", input: "Actor", required: true, offer: offer()),
                        field(
                            "f-height", "Height", type: "number", value: "178", rawInput: #"{"value":178}"#,
                            offer: offer(min: 0, max: 300)
                        ),
                        field("f-commute", "Commute", type: "duration", value: "1 h 30", rawInput: #"{"value":90}"#, offer: offer()),
                        field("f-actor", "Actor", type: "boolean", value: "Yes", rawInput: #"{"value":true}"#, offer: offer()),
                        field(
                            "f-gender", "Gender", type: "select", value: "Male", required: true, rawInput: #"{"value":1}"#,
                            offer: offer(items: [(1, "Male"), (2, "Female"), (3, "Other")])
                        ),
                        field("f-contract", "Contract", type: "radio", offer: offer(items: [(4, "Full time"), (5, "Part time")])),
                        field(
                            "f-hobbies", "Hobbies", type: "multiselect", value: "Food, Ballet", choices: ["Food", "Ballet"],
                            rawInput: #"{"value":[6,9]}"#,
                            offer: offer(
                                items: [(6, "Food"), (7, "Acting"), (8, "Sandwiches"), (9, "Ballet")],
                                inactive: [9],
                                newChoices: true
                            )
                        ),
                        field("f-notes", "Notes", type: "textarea", hidden: true),
                        field("f-avatar", "Picture", type: "avatar"),
                        field("f-legacy", "Legacy", type: "select", value: "Old"),
                    ]),
                    section("s-connect", "Ways to connect", fields: [
                        field(
                            "f-phone", "Phone", type: "phone", value: "+1 212 555 0100 (Mobile)",
                            rawInput: #"{"value":"+1 212 555 0100","label_id":31,"label_wording":null}"#,
                            offer: offer(items: [(31, "Mobile"), (32, "Work"), (33, "Other")], wording: 33)
                        ),
                        field("f-email", "Email", type: "email", value: "joey@example.com", input: "joey@example.com", offer: offer()),
                        field("f-site", "Website", type: "url", offer: offer()),
                        field(
                            "f-home", "Address", type: "address", value: "Apartment 19, New York",
                            rawInput: """
                            {"value":{"po_box":"","extended":"Apartment 19","street":"90 Bedford Street","city":"New York",\
                            "region":"NY","postal_code":"10014","country":"US"},"label_id":41}
                            """,
                            offer: offer(items: [(41, "Home"), (42, "Work")])
                        ),
                    ]),
                    section("s-dates", "Dates", fields: [
                        field(
                            "f-birthday", "Birthday", type: "recurring_date", value: "9 January",
                            reminder: "Remind me every year", rawInput: #"{"value":"1968-01-09","year_is_unknown":true}"#,
                            offer: offer(reminder: true, yearMayBeUnknown: true),
                            reminderInput: #"{"cadence":"yearly","interval":1,"time":"09:00","timezone":"America/New_York","name":null}"#
                        ),
                        field("f-audition", "Next audition", type: "date", offer: offer(reminder: true)),
                    ]),
                    section("s-more", "More", fields: [
                        field(
                            "f-friend", "Best friend", type: "relation", value: "Chandler Bing",
                            record: record("contact", "chandlerbing", "Chandler Bing", initials: "CB", colour: "#3f5fd0"),
                            rawInput: #"{"value":"chandlerbing"}"#,
                            offer: offer(relation: #"{"target":"contact"}"#)
                        ),
                        field(
                            "f-agency", "Agency", type: "relation",
                            offer: offer(relation: #"{"target":"entity","entity_type":{"id":"et-org","name":"Organization"}}"#)
                        ),
                        field(
                            "f-headshot", "Headshot", type: "file", file: file("file-1", "headshot.pdf", "application/pdf", 1200),
                            offer: offer(accepted: ["application/pdf"], maxFileSize: 2000, uploads: true)
                        ),
                        repeater("f-agents", "Agents", rows: [
                            [field("f-agent", "Agent", type: "text", value: "Estelle", input: "Estelle", offer: offer())],
                        ], offer: offer(rowsMin: 0, rowsMax: 2, rowFields: [field("f-agent", "Agent", type: "text", offer: offer())])),
                    ]),
                    section("s-layout", "Layout only", fields: [
                        field("f-heading", "Heading", type: "heading", storesValue: false),
                        field("f-tip", "", type: "help", storesValue: false, help: "Nothing to change here."),
                    ]),
                ]),
            ])
        )

        /// `PUT …/contacts/{c}/sections/{s}`, or its multipart `POST` with `_method=PUT`; nil for any
        /// other route. `route` is what follows `/api/v1/vaults`.
        func sectionSave(_ request: Request, route: String) -> Answer? {
            let parts = route.split(separator: "/").map(String.init)
            guard ["PUT", "POST"].contains(request.method), parts.count == 5, parts[1] == "contacts", parts[3] == "sections" else {
                return nil
            }
            guard request.headers["Authorization"]?.hasPrefix("Bearer ") == true else {
                return .json(401, #"{"message":"Unauthenticated."}"#)
            }
            let (vault, contact, section) = (parts[0], parts[2], parts[4])
            return state.withLock { state in
                guard state.settings.vaults.contains(where: { $0.id == vault }), !state.settings.goneVaultIDs.contains(vault),
                      var sheet = state.settings.contactSheets[contact], sheet.pages.contains(#"{"id":"\#(section)","#)
                else { return Self.notFound }
                if state.settings.failingContactRoutes.contains(.section) {
                    return .failure(.notConnectedToInternet)
                }
                if request.method == "PUT", let sent = try? JSONSerialization.jsonObject(with: request.body) as? [String: Any],
                   let fields = sent["fields"] as? [String: Any]
                {
                    sheet.pages = Self.writing(fields, into: sheet.pages)
                    state.settings.contactSheets[contact] = sheet
                }
                return .json(200, #"{"data":\#(sheet.contact)}"#)
            }
        }

        /// `GET /api/v1/countries`; nil for any other route.
        func countryList(_ request: Request, settings: Settings) -> Answer? {
            guard request.method == "GET", request.url.path().hasSuffix("/api/v1/countries") else { return nil }
            guard request.headers["Authorization"]?.hasPrefix("Bearer ") == true else {
                return .json(401, #"{"message":"Unauthenticated."}"#)
            }
            if settings.failingContactRoutes.contains(.countries) {
                return .failure(.notConnectedToInternet)
            }
            return .json(200, #"{"data":[\#(Self.countries.joined(separator: ","))]}"#)
        }

        /// The pages with each top-level field sent holding its new value: as `input.value`, and as
        /// `value` written plainly (the real instance formats it).
        private static func writing(_ sent: [String: Any], into pages: String) -> String {
            guard var document = try? JSONSerialization.jsonObject(with: Data(pages.utf8)) as? [String: Any],
                  var attributes = document["attributes"] as? [String: Any],
                  var pageList = attributes["pages"] as? [[String: Any]]
            else { return pages }
            for pageIndex in pageList.indices {
                guard var sections = pageList[pageIndex]["sections"] as? [[String: Any]] else { continue }
                for sectionIndex in sections.indices {
                    guard var fields = sections[sectionIndex]["fields"] as? [[String: Any]] else { continue }
                    for fieldIndex in fields.indices {
                        guard let id = fields[fieldIndex]["id"] as? String, let value = sent[id], !(value is [Any]) else { continue }
                        if value is NSNull {
                            fields[fieldIndex]["value"] = NSNull()
                            fields[fieldIndex]["input"] = NSNull()
                        } else {
                            fields[fieldIndex]["value"] = "\(value)"
                            var input = fields[fieldIndex]["input"] as? [String: Any] ?? [:]
                            input["value"] = value
                            fields[fieldIndex]["input"] = input
                        }
                    }
                    sections[sectionIndex]["fields"] = fields
                }
                pageList[pageIndex]["sections"] = sections
            }
            attributes["pages"] = pageList
            document["attributes"] = attributes
            guard let data = try? JSONSerialization.data(withJSONObject: document, options: [.sortedKeys]),
                  let json = String(data: data, encoding: .utf8)
            else { return pages }
            return json
        }

        /// What a field accepts, as `offer` in the pages answer (monicahq/monica#8160).
        static func offer(
            items: [(Int, String)] = [], inactive: Set<Int> = [], wording: Int? = nil, newChoices: Bool = false,
            min: Double? = nil, max: Double? = nil, accepted: [String] = [], maxFileSize: Int? = nil, uploads: Bool? = nil,
            relation: String? = nil, rowsMin: Int? = nil, rowsMax: Int? = nil, rowFields: [String]? = nil,
            reminder: Bool = false, yearMayBeUnknown: Bool = false
        ) -> String {
            let itemsJSON = items.map { id, label in
                #"{"id":\#(id),"label":\#(text(label)),"is_active":\#(!inactive.contains(id)),"takes_wording":\#(id == wording)}"#
            }.joined(separator: ",")
            func number(_ value: (some Numeric)?) -> String {
                value.map { "\($0)" } ?? "null"
            }
            return """
            {"items":[\(itemsJSON)],"takes_new_choices":\(newChoices),"min":\(number(min)),"max":\(number(max)),\
            "accepted_mime_types":[\(accepted.map(text).joined(separator: ","))],"max_file_size":\(number(maxFileSize)),\
            "uploads_available":\(uploads.map(String.init) ?? "null"),"relation":\(relation ?? "null"),\
            "rows_min":\(number(rowsMin)),"rows_max":\(number(rowsMax)),\
            "fields":\(rowFields.map { "[" + $0.joined(separator: ",") + "]" } ?? "null"),\
            "takes_reminder":\(reminder),"year_may_be_unknown":\(yearMayBeUnknown)}
            """
        }
    }
#endif
