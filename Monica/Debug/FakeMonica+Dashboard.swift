#if DEBUG
    import Foundation

    /// The dashboard of the fake Monica's vaults: what `GET /api/v1/vaults/{v}/life-events`,
    /// `…/reminder-occurrences` and `…/contacts` answer, as `resources/docs/api/22-life-events.php`,
    /// `20-reminders.php` and `06-contacts.php` describe them. See
    /// `specs/006-vault-dashboard/contracts/monica-api.md`.
    extension FakeMonica {
        /// A life event, already in the instance's order (the most recent first).
        struct LifeEvent: Sendable {
            var id: String
            var name: String
            var happenedOn: String
            var precision = "day"
            var participants: [String] = []
        }

        /// A reminder date, already in the instance's order (earliest first).
        struct ReminderDate: Sendable {
            var id: String?
            var reminder = "r1"
            var name: String
            var date: String
            var category: String?
            /// `contact`, `group`...; nil for none.
            var subjectType: String? = "contact"
            var subjectID = "c1"
            var subjectName = ""
        }

        /// A contact of a vault, as the contacts list gives it.
        struct Contact: Sendable {
            var id: String
            var name: String
            var isFavourite = false
            /// Unix seconds; nil when never viewed.
            var lastConsultedAt: TimeInterval?
            /// The photo's bytes; nil without a photo.
            var photo: Data?
        }

        /// What one vault's dashboard holds.
        struct Dashboard: Sendable {
            var lifeEvents: [LifeEvent] = []
            var reminderDates: [ReminderDate] = []
            var contacts: [Contact] = []
        }

        /// The dashboard routes the fake can be told to fail.
        enum DashboardRoute: String, Sendable {
            case lifeEvents = "life-events"
            case reminderDates = "reminder-occurrences"
            case contacts
        }

        /// The design's dashboard, for the `personal` vault of `threeVaults`.
        static let personalDashboard = Dashboard(
            lifeEvents: [
                LifeEvent(id: "e1", name: "Trip to London", happenedOn: "2026-11-23", participants: ["Phoebe Buffay", "Richard Burke"]),
                LifeEvent(id: "e2", name: "Cooking class", happenedOn: "2026-11-13", participants: ["Gunther", "Joey Tribbiani"]),
                LifeEvent(
                    id: "e3",
                    name: "Coffee at Central Perk",
                    happenedOn: "2026-11-11",
                    participants: ["Rachel Green", "Erica Bing", "Nora Bing"]
                ),
                LifeEvent(id: "e4", name: "Game night", happenedOn: "2026-11-07", participants: ["Phoebe Buffay"]),
            ],
            reminderDates: [
                ReminderDate(
                    id: "o1",
                    name: "Call Joey about the audition",
                    date: "2026-11-30",
                    category: "overdue",
                    subjectID: "joey",
                    subjectName: "Joey Tribbiani"
                ),
                ReminderDate(
                    id: "o2",
                    name: "Rachel Green's birthday",
                    date: "2026-12-05",
                    category: "upcoming",
                    subjectID: "rachel",
                    subjectName: "Rachel Green"
                ),
                ReminderDate(
                    id: nil,
                    reminder: "r3",
                    name: "Book club night",
                    date: "2026-12-08",
                    category: "upcoming",
                    subjectType: "group",
                    subjectName: "Book club"
                ),
            ],
            contacts: [
                Contact(id: "phoebe", name: "Phoebe Buffay", isFavourite: true, lastConsultedAt: 1_800_000_000, photo: Data("phoebe".utf8)),
                Contact(id: "rachel", name: "Rachel Green", isFavourite: true),
                Contact(id: "judy", name: "Judy Geller", isFavourite: true, lastConsultedAt: 1_799_900_000),
                Contact(id: "nora", name: "Nora Bing", lastConsultedAt: 1_799_990_000),
                Contact(id: "gunther", name: "Gunther"),
            ]
        )

        /// A dashboard route of `vault`, answered here; nil for any other route. `route` is what
        /// follows `/api/v1/vaults/{vault}`.
        func dashboard(_ request: Request, vault: String, route: String, settings: Settings) -> Answer? {
            guard request.method == "GET", let kind = DashboardRoute(rawValue: String(route.dropFirst())) else { return nil }
            guard settings.vaults.contains(where: { $0.id == vault }) else { return .json(404, #"{"message":"Not found."}"#) }
            if settings.failingDashboardRoutes.contains(kind) {
                return .failure(.notConnectedToInternet)
            }
            let items = URLComponents(url: request.url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            func value(_ name: String) -> String? {
                items.first { $0.name == name }?.value
            }
            let perPage = min(max(value("per_page").flatMap(Int.init) ?? 25, 1), 100)
            let dashboard = settings.dashboards[vault] ?? Dashboard()
            switch kind {
            case .lifeEvents:
                return Self.page(dashboard.lifeEvents.map(Self.json), perPage: perPage)
            case .reminderDates:
                return Self.page(dashboard.reminderDates.map(Self.json), perPage: perPage)
            case .contacts:
                return contacts(dashboard.contacts, query: value, perPage: perPage, vault: vault, settings: settings)
            }
        }

        /// `GET …/contacts`, with the grouping (`filter`), order (`sort`, `direction`) and page asked.
        private func contacts(
            _ contacts: [Contact], query: (String) -> String?, perPage: Int, vault: String, settings: Settings
        ) -> Answer {
            var contacts = query("filter") == "favourites" ? contacts.filter(\.isFavourite) : contacts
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
            return Self.page(contacts.map { Self.json($0, vault: vault, base: base) }, perPage: perPage)
        }

        private static let invalidSort = Answer.json(
            422, #"{"message":"The selected sort is invalid.","errors":{"sort":["The selected sort is invalid."]}}"#
        )

        /// The photo of a contact of a vault's dashboard, or nil when it has none.
        static func dashboardPhoto(vault: String, contact: String, settings: Settings) -> Data? {
            settings.dashboards[vault]?.contacts.first { $0.id == contact }?.photo
        }

        private static func page(_ rows: [String], perPage: Int) -> Answer {
            let data = rows.prefix(perPage).joined(separator: ",")
            return .json(200, #"{"data":[\#(data)],"meta":{"page":1,"per_page":\#(perPage),"total":\#(rows.count)}}"#)
        }

        private static func json(_ event: LifeEvent) -> String {
            let participants = event.participants.enumerated().map { index, name in
                #"{"id":"p\#(index)","name":\#(text(name)),"position":\#(index),"role":null,"notes":null}"#
            }.joined(separator: ",")
            return """
            {"type":"life_event","id":"\(event.id)","attributes":{"name":\(text(event.name)),"title":null,\
            "happened_on":"\(event.happenedOn)","date_precision":"\(event.precision)","participants":[\(participants)]}}
            """
        }

        private static func json(_ date: ReminderDate) -> String {
            let id = date.id.map { "\"\($0)\"" } ?? "null"
            let category = date.category.map { "\"\($0)\"" } ?? "null"
            let subject = date.subjectType.map { type in
                #"{"type":"\#(type)","id":"\#(date.subjectID)","name":\#(text(date.subjectName))}"#
            } ?? "null"
            return """
            {"type":"reminder_occurrence","id":\(id),"attributes":{"reminder":"\(date.reminder)","name":\(text(date.name)),\
            "date":"\(date.date)","category":\(category),"subject":\(subject)}}
            """
        }

        private static func json(_ contact: Contact, vault: String, base: String) -> String {
            let file = "f-\(contact.id)"
            let avatar = contact.photo == nil ? "null" : #"{"id":"\#(file)","url":"\#(base)/vaults/\#(vault)/files/\#(file)"}"#
            let consulted = contact.lastConsultedAt.map { String(Int($0)) } ?? "null"
            return """
            {"type":"contact","id":"\(contact.id)","attributes":{"name":\(text(contact.name)),"avatar":\(avatar),\
            "is_favourite":\(contact.isFavourite),"last_consulted_at":\(consulted)}}
            """
        }

        private static func text(_ value: String) -> String {
            (try? JSONSerialization.data(withJSONObject: [value]))
                .flatMap { String(data: $0, encoding: .utf8) }
                .map { String($0.dropFirst().dropLast()) } ?? "\"\""
        }
    }
#endif
