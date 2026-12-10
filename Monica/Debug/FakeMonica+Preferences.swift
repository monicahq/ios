// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

#if DEBUG
    import Foundation

    /// What the fake Monica answers about the signed-in person's preferences, as
    /// `resources/docs/api/03-profile.php` describes them since monicahq/monica#8176: the language and
    /// the formats, the time zone, the list of vaults, and the lists of languages and time zones. See
    /// `specs/018-account-preferences/contracts/monica-api.md`.
    extension FakeMonica {
        static let languages = [
            #"{"code":"de_DE","label":"Deutsch","region":"Deutschland","date_format":"d/m/Y","#
                + #""number_format":"dot_comma","is_default":false}"#,
            #"{"code":"en","label":"English","region":"United States","date_format":"m/d/Y","#
                + #""number_format":"comma_dot","is_default":true}"#,
            #"{"code":"fr_FR","label":"Français","region":"France","date_format":"d/m/Y","#
                + #""number_format":"space_comma","is_default":false}"#,
        ]

        /// The zones of the fake's search, ordered by city as the instance orders them.
        static let timezones = [
            TimeZoneEntry(timezone: "Atlantic/Azores", city: "Azores", country: "Portugal"),
            TimeZoneEntry(timezone: "Europe/Berlin", city: "Berlin", country: "Germany"),
            TimeZoneEntry(timezone: "America/Chicago", city: "Chicago", country: "United States"),
            TimeZoneEntry(timezone: "Asia/Kolkata", city: "Kolkata", country: "India"),
            TimeZoneEntry(timezone: "Europe/Lisbon", city: "Lisbon", country: "Portugal"),
            TimeZoneEntry(timezone: "Europe/London", city: "London", country: "United Kingdom"),
            TimeZoneEntry(timezone: "America/Los_Angeles", city: "Los Angeles", country: "United States"),
            TimeZoneEntry(timezone: "Europe/Madrid", city: "Madrid", country: "Spain"),
            TimeZoneEntry(timezone: "America/New_York", city: "New York", country: "United States"),
            TimeZoneEntry(timezone: "Europe/Paris", city: "Paris", country: "France"),
            TimeZoneEntry(timezone: "America/Sao_Paulo", city: "São Paulo", country: "Brazil"),
            TimeZoneEntry(timezone: "Asia/Tokyo", city: "Tokyo", country: "Japan"),
            TimeZoneEntry(timezone: "Antarctica/Troll", city: "Troll", country: ""),
        ]

        /// A change of the preferences, or one of the two lists, answered here; nil for any other route.
        func preferences(_ request: Request, settings _: Settings) -> Answer? {
            guard let route = Self.preferencesRoute(of: request) else { return nil }
            guard request.headers["Authorization"]?.hasPrefix("Bearer ") == true else {
                return .json(401, #"{"message":"Unauthenticated."}"#)
            }
            let base = String(request.url.absoluteString.dropLast(route.count))
            let sent = (try? JSONSerialization.jsonObject(with: request.body) as? [String: Any]) ?? [:]
            return state.withLock { state -> Answer in
                var person = state.settings.person
                defer { state.settings.person = person }
                guard !person.isDeleted else { return .json(401, #"{"message":"Unauthenticated."}"#) }
                return Self.answer(route, sent: sent, person: &person, base: base)
            }
        }

        private static func preferencesRoute(of request: Request) -> String? {
            let path = request.url.path()
            return switch request.method {
            case "PUT": ["/api/v1/me/preferences", "/api/v1/me/timezone", "/api/v1/me/vault-list"].first { path.hasSuffix($0) }
            case "GET": ["/api/v1/languages", "/api/v1/timezones"].first { path.hasSuffix($0) }
            default: nil
            }
        }

        private static func answer(_ route: String, sent: [String: Any], person: inout Person, base: String) -> Answer {
            switch route {
            case "/api/v1/me/timezone":
                return changeTimezone(sent, person: &person, base: base)
            case "/api/v1/me/vault-list":
                guard let shown = sent["shows_vault_list"] as? Bool else {
                    return refusal("shows_vault_list", "The shows vault list field must be true or false.")
                }
                person.showsVaultList = shown
                return .json(200, meJSON(person, base: base))
            default:
                // The routes monicahq/monica#8176 added.
                guard person.hasPreferencesAPI else { return notFound }
                return switch route {
                case "/api/v1/languages": .json(200, #"{"data":[\#(languages.joined(separator: ","))]}"#)
                case "/api/v1/timezones": .json(200, timezonesJSON)
                default: changePreferences(sent, person: &person, base: base)
                }
            }
        }

        private static var timezonesJSON: String {
            let zones = timezones.map { #"{"timezone":"\#($0.timezone)","city":\#(text($0.city)),"country":\#(text($0.country))}"# }
            return #"{"data":[\#(zones.joined(separator: ","))]}"#
        }

        /// PHP's `timezone:all`: any zone the system knows, not only those of the search.
        private static func changeTimezone(_ sent: [String: Any], person: inout Person, base: String) -> Answer {
            guard let zone = sent["timezone"] as? String,
                  TimeZone.knownTimeZoneIdentifiers.contains(zone) || timezones.contains(where: { $0.timezone == zone })
            else {
                return refusal("timezone", "That is not a time zone the application knows. Search for the nearest city instead.")
            }
            person.timezone = zone
            return .json(200, meJSON(person, base: base))
        }

        /// The web's rules: each field optional, a format sent as null follows the language again.
        private static func changePreferences(_ sent: [String: Any], person: inout Person, base: String) -> Answer {
            if let locale = sent["locale"] {
                guard let code = locale as? String, languages.contains(where: { $0.contains(#""code":"\#(code)""#) }) else {
                    return refusal("locale", "The selected locale is invalid.")
                }
                person.locale = code
            }
            if let format = sent["time_format"] {
                guard let value = format as? String, TimeFormat(rawValue: value) != nil else {
                    return refusal("time_format", "The selected time format is invalid.")
                }
                person.timeFormat = value
            }
            if let format = sent["date_format"] {
                let value = format as? String
                guard format is NSNull || value.flatMap(DateFormat.init) != nil else {
                    return refusal("date_format", "The selected date format is invalid.")
                }
                person.dateFormat = value
            }
            if let format = sent["number_format"] {
                let value = format as? String
                guard format is NSNull || value.flatMap(NumberFormat.init) != nil else {
                    return refusal("number_format", "The selected number format is invalid.")
                }
                person.numberFormat = value
            }
            if let readable = sent["uses_readable_addresses"] {
                guard let isOn = readable as? Bool else {
                    return refusal("uses_readable_addresses", "The uses readable addresses field must be true or false.")
                }
                person.usesReadableAddresses = isOn
            }
            return .json(200, meJSON(person, base: base))
        }

        static func optional(_ value: String?) -> String {
            value.map(text) ?? "null"
        }
    }
#endif
