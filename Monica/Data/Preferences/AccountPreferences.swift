// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// How a time of day is written. The raw value is the API's `time_format`.
enum TimeFormat: String, Codable, CaseIterable, Sendable {
    case twentyFour = "24"
    case twelve = "12"
}

/// The order the parts of a date are written in. The raw value is the API's `date_format`, a PHP
/// format.
enum DateFormat: String, Codable, CaseIterable, Sendable {
    case dayFirst = "d/m/Y"
    case monthFirst = "m/d/Y"
    case yearFirst = "Y-m-d"
    case monthSpelled = "j F Y"
}

/// The separators between the thousands and before the decimals. The raw value is the API's
/// `number_format`.
enum NumberFormat: String, Codable, CaseIterable, Sendable {
    case commaDot = "comma_dot"
    case dotComma = "dot_comma"
    case spaceComma = "space_comma"
    case noSeparator = "no_separator"
}

/// A language the instance offers, as `GET /api/v1/languages` lists it, with what "Follow the
/// language" means for it.
struct Language: Codable, Equatable, Sendable, Identifiable {
    let code: String
    let label: String
    let region: String
    let dateFormat: DateFormat
    let numberFormat: NumberFormat
    /// The language the request was answered in: the one a person who never chose reads in.
    let isDefault: Bool

    var id: String {
        code
    }

    /// The code as a BCP 47 tag, for VoiceOver to read the label in its own language.
    var speechLanguage: String {
        code.replacingOccurrences(of: "_", with: "-")
    }

    init(code: String, label: String, region: String, dateFormat: DateFormat, numberFormat: NumberFormat, isDefault: Bool) {
        self.code = code
        self.label = label
        self.region = region
        self.dateFormat = dateFormat
        self.numberFormat = numberFormat
        self.isDefault = isDefault
    }

    private enum CodingKeys: String, CodingKey {
        case code
        case label
        case region
        case dateFormat = "date_format"
        case numberFormat = "number_format"
        case isDefault = "is_default"
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        code = try container.decode(String.self, forKey: .code)
        label = try container.decode(String.self, forKey: .label)
        region = try container.decodeIfPresent(String.self, forKey: .region) ?? ""
        // A format added to the web later reads as the web's first one.
        dateFormat = try (container.decodeIfPresent(String.self, forKey: .dateFormat)).flatMap(DateFormat.init) ?? .dayFirst
        numberFormat = try (container.decodeIfPresent(String.self, forKey: .numberFormat)).flatMap(NumberFormat.init) ?? .commaDot
        isDefault = try container.decodeIfPresent(Bool.self, forKey: .isDefault) ?? false
    }
}

/// A time zone the instance offers, as `GET /api/v1/timezones` lists it, named in the app's language.
struct TimeZoneEntry: Codable, Equatable, Sendable, Identifiable {
    let timezone: String
    let city: String
    /// Empty for a zone in no country.
    let country: String

    var id: String {
        timezone
    }

    /// "Lisbon, Portugal", or the city alone, as the web writes it.
    var name: String {
        country.isEmpty ? city : "\(city), \(country)"
    }

    /// What the search looks into, as the web's search index.
    var searchText: String {
        "\(city) \(country) \(timezone)".lowercased()
    }
}

/// How the signed-in person's account reads to them, as `GET /api/v1/me` says it. Kept inside the
/// profile in the offline copy. See `specs/018-account-preferences/data-model.md`.
struct AccountPreferences: Codable, Equatable, Sendable {
    /// Nil: the person never chose, and reads in the language the request is answered in.
    var locale: String?
    var timeFormat: TimeFormat
    /// Nil: follow the language.
    var dateFormat: DateFormat?
    /// Nil: follow the language.
    var numberFormat: NumberFormat?
    /// Nil: the instance is older than the preferences API (monicahq/monica#8176).
    var usesReadableAddresses: Bool?
    var showsVaultList: Bool
    var timezone: String
    /// The description of the current language, kept for reading offline.
    var language: Language?
    /// The description of the current zone, kept for reading offline.
    var zone: TimeZoneEntry?

    /// Whether the instance can change the language, the formats and the links.
    var isAvailable: Bool {
        usesReadableAddresses != nil
    }
}

/// What one choice sends to `PUT /api/v1/me/preferences`: a single field, the others keeping their
/// value on the instance.
enum PreferencesChange: Equatable, Sendable {
    case locale(String)
    case timeFormat(TimeFormat)
    /// Nil: follow the language again.
    case dateFormat(DateFormat?)
    /// Nil: follow the language again.
    case numberFormat(NumberFormat?)
    case readableAddresses(Bool)

    /// The JSON body, with an explicit `null` to follow the language.
    var body: Data {
        let pair: (String, Any) = switch self {
        case let .locale(code): ("locale", code)
        case let .timeFormat(format): ("time_format", format.rawValue)
        case let .dateFormat(format): ("date_format", format?.rawValue ?? NSNull())
        case let .numberFormat(format): ("number_format", format?.rawValue ?? NSNull())
        case let .readableAddresses(isOn): ("uses_readable_addresses", isOn)
        }
        return (try? JSONSerialization.data(withJSONObject: [pair.0: pair.1])) ?? Data("{}".utf8)
    }
}
