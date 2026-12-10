// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

#if DEBUG
    import Foundation

    /// The vaults of the fake Monica: what `GET` and `POST /api/v1/vaults`,
    /// `GET /api/v1/vaults/{id}` and `GET /api/v1/vaults/{id}/contacts/{id}/avatar` answer, from the
    /// vaults in its settings.
    extension FakeMonica {
        /// An unreachable instance, or a vault route, answered here; nil for the other routes.
        func vaultsOrUnreachable(_ request: Request, settings: Settings) -> Answer? {
            if settings.unreachable {
                return .failure(.cannotConnectToHost)
            }
            guard let range = request.url.path().range(of: "/api/v1/vaults") else { return nil }
            let route = String(request.url.path()[range.upperBound...])
            return knowledge(request, route: route, settings: settings) ?? contactEdit(request, route: route) ?? sectionSave(
                request,
                route: route
            ) ?? favourite(request, route: route)
                ?? contactPage(request, route: route, settings: settings)
                ?? vaults(request, route: route)
        }

        /// A typical account's vaults: one default, and the three ways of counting contacts.
        static let threeVaults = [
            Vault(id: "personal", name: "Personal", description: "Friends and the people I meet.", isDefault: true, contactCount: 25),
            Vault(id: "family", name: "Family", colour: "#4f8a49", contactCount: 1),
            Vault(id: "work", name: "Work", description: "Dunder Mifflin, Scranton branch.", colour: "#9a6a24"),
        ]

        /// `GET /api/v1/vaults`, `GET /api/v1/vaults/{id}` and `POST /api/v1/vaults`, as
        /// `resources/docs/api/05-vaults.php` describes them. `route` is what follows `/api/v1/vaults`.
        func vaults(_ request: Request, route: String) -> Answer {
            guard request.headers["Authorization"]?.hasPrefix("Bearer ") == true else {
                return .json(401, #"{"message":"Unauthenticated."}"#)
            }
            return state.withLock { state in
                switch (request.method, route) {
                case ("GET", ""):
                    state.vaultListCount += 1
                    if let limit = state.settings.vaultListFailsAfter, state.vaultListCount > limit {
                        return .failure(.notConnectedToInternet)
                    }
                    let answer = vaultPage(state.settings, query: request.url)
                    let delay = state.settings.vaultListDelay
                    return delay > 0 ? .delayed(delay, answer) : answer
                case ("POST", ""):
                    return create(request.body, in: &state.settings)
                case ("GET", _) where route.split(separator: "/").count == 2:
                    let parts = route.split(separator: "/").map(String.init)
                    if parts[1] == "search" {
                        return search(request, vault: parts[0], settings: state.settings)
                    }
                    return dashboard(request, vault: parts[0], route: "/" + parts[1], settings: state.settings)
                        ?? .json(404, #"{"message":"Not found."}"#)
                case ("GET", _) where route.hasSuffix("/avatar"):
                    return Self.avatar(route: route, settings: state.settings)
                case ("GET", _):
                    let id = String(route.dropFirst())
                    guard !state.settings.goneVaultIDs.contains(id),
                          let vault = state.settings.vaults.first(where: { $0.id == id })
                    else { return .json(404, #"{"message":"Not found."}"#) }
                    return .json(200, #"{"data":\#(json(vault, position: 1, settings: state.settings))}"#)
                default:
                    return .json(405, #"{"message":"Method not allowed."}"#)
                }
            }
        }

        private func vaultPage(_ settings: Settings, query url: URL) -> Answer {
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            var vaults = settings.vaults
            if settings.sendsCardValues, items.contains(where: { $0.name == "sort" && $0.value == "recent" }) {
                vaults = Self.recentFirst(vaults)
            }
            func number(_ name: String, _ fallback: Int) -> Int {
                items.first { $0.name == name }?.value.flatMap(Int.init) ?? fallback
            }
            let page = max(number("page", 1), 1)
            let perPage = min(max(number("per_page", 25), 1), 100)
            let start = min((page - 1) * perPage, vaults.count)
            let slice = vaults[start ..< min(start + perPage, vaults.count)]
            let data = slice.map { vault in
                json(vault, position: (settings.vaults.firstIndex { $0.id == vault.id } ?? 0) + 1, settings: settings)
            }.joined(separator: ",")
            return .json(200, #"{"data":[\#(data)],"meta":{"page":\#(page),"per_page":\#(perPage),"total":\#(vaults.count)}}"#)
        }

        /// The web's order: last visit first, never opened last, then the arranged order.
        private static func recentFirst(_ vaults: [Vault]) -> [Vault] {
            vaults.enumerated().sorted { first, second in
                switch (first.element.lastVisitedAt, second.element.lastVisitedAt) {
                case let (.some(visitedFirst), .some(visitedSecond)) where visitedFirst != visitedSecond: visitedFirst > visitedSecond
                case (.some, .none): true
                case (.none, .some): false
                default: first.offset < second.offset
                }
            }.map(\.element)
        }

        /// `GET /api/v1/vaults/{vault}/contacts/{contact}/avatar`: the photo, or 404.
        private static func avatar(route: String, settings: Settings) -> Answer {
            let parts = route.split(separator: "/").map(String.init)
            guard parts.count == 4, parts[1] == "contacts",
                  let vault = settings.vaults.first(where: { $0.id == parts[0] })
            else { return .json(404, #"{"message":"Not found."}"#) }
            if let photo = dashboardPhoto(vault: vault.id, contact: parts[2], settings: settings) {
                return .data(200, photo, contentType: "image/webp")
            }
            guard let face = vault.faces.first(where: { $0.id == parts[2] }), let photo = face.photo, !face.photoGone
            else { return .json(404, #"{"message":"Not found."}"#) }
            return .data(200, photo, contentType: face.contentType)
        }

        private func create(_ body: Data, in settings: inout Settings) -> Answer {
            let fields = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] ?? [:]
            let name = (fields["name"] as? String)?.trimmingCharacters(in: .whitespaces) ?? ""
            if name.isEmpty {
                return Self.refusal("The name field is required.")
            }
            if let limit = settings.vaultLimit, settings.vaults.count >= limit {
                return Self.refusal("The free plan holds \(limit) vault, and this account already has it. Full access lifts the ceiling.")
            }
            let makeDefault = settings.vaults.isEmpty || fields["is_default"] as? Bool == true
            if makeDefault {
                for index in settings.vaults.indices {
                    settings.vaults[index].isDefault = false
                }
            }
            let vault = Vault(
                id: UUID().uuidString.lowercased(),
                name: name,
                description: fields["description"] as? String,
                colour: fields["colour"] as? String ?? "#3f5fd0",
                isDefault: makeDefault
            )
            settings.vaults.append(vault)
            return .json(201, #"{"data":\#(json(vault, position: settings.vaults.count, settings: settings))}"#)
        }

        private static func refusal(_ message: String) -> Answer {
            let text = jsonString(message)
            return .json(422, #"{"message":\#(text),"errors":{"name":[\#(text)]}}"#)
        }

        private func json(_ vault: Vault, position: Int, settings: Settings) -> String {
            let description = vault.description.map(Self.jsonString) ?? "null"
            return """
            {"type":"vault","id":"\(vault.id)","attributes":{"slug":"\(vault.id)","name":\(Self.jsonString(vault.name)),\
            "description":\(description),"colour":"\(vault.colour)","position":\(position),\
            "is_default":\(vault.isDefault),"contact_count":\(vault.contactCount),"shows_people":true,\
            "shows_things":true,"shows_knowledge":true,"created_at":1756252800,"updated_at":1756252800\
            \(settings.sendsCardValues ? cardValues(vault) : "")},\
            "links":{"self":"https://monica.test/api/v1/vaults/\(vault.id)","web":"https://monica.test/vaults/\(vault.id)"}}
            """
        }

        /// The attributes Monica PR #8062 added, with their leading comma.
        private func cardValues(_ vault: Vault) -> String {
            let visited = vault.lastVisitedAt.map { String(Int($0)) } ?? "null"
            let faces = vault.faces.prefix(4).map { face in
                let address = face.photo == nil ? "null" : #""\#(base)/api/v1/vaults/\#(vault.id)/contacts/\#(face.id)/avatar""#
                return #"{"id":"\#(face.id)","name":\#(Self.jsonString(face.name)),"avatar_url":\#(address)}"#
            }.joined(separator: ",")
            return #","last_visited_at":\#(visited),"faces":[\#(faces)],"upcoming_reminder_count":\#(vault.upcomingReminderCount)"#
        }

        private static func jsonString(_ text: String) -> String {
            (try? JSONSerialization.data(withJSONObject: [text], options: [.fragmentsAllowed]))
                .flatMap { String(data: $0, encoding: .utf8) }
                .map { String($0.dropFirst().dropLast()) } ?? "\"\""
        }
    }
#endif
