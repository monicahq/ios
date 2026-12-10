// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

// What the edit screen changes about a contact and how it says it to the instance. See
// `specs/014-contact-edit/data-model.md`.

/// A part of the name the edit screen shows, with the key the API knows it by.
enum NameField: String, CaseIterable, Hashable, Sendable {
    case prefix
    case firstName = "first_name"
    case middleName = "middle_name"
    case lastName = "last_name"
    case suffix
    case nickname
    case maidenName = "maiden_name"

    /// What the contact holds for this part.
    func value(in summary: ContactSummary) -> String? {
        switch self {
        case .prefix: summary.prefix
        case .firstName: summary.firstName
        case .middleName: summary.middleName
        case .lastName: summary.lastName
        case .suffix: summary.suffix
        case .nickname: summary.nickname
        case .maidenName: summary.maidenName
        }
    }
}

/// The name as the edit screen holds it while it is typed: what `PUT …/name` changes.
struct NameDraft: Equatable, Sendable {
    var values: [NameField: String]
    var nameOrder: NameOrder?

    init(_ summary: ContactSummary) {
        values = Dictionary(uniqueKeysWithValues: NameField.allCases.map { ($0, $0.value(in: summary) ?? "") })
        nameOrder = summary.nameOrder
    }

    subscript(field: NameField) -> String {
        get { values[field] ?? "" }
        set { values[field] = newValue }
    }

    /// Only what differs from `summary`, by API key: a part emptied is nil, which clears it; a part
    /// left as it was is not sent, so a change made on the web meanwhile stays.
    func changes(from summary: ContactSummary) -> [String: String?] {
        var changes: [String: String?] = [:]
        for field in NameField.allCases {
            let typed = Self.cleaned(self[field])
            if typed != Self.cleaned(field.value(in: summary) ?? "") {
                // `updateValue`: a nil assigned through the subscript would drop the key instead.
                changes.updateValue(typed, forKey: field.rawValue)
            }
        }
        if nameOrder != summary.nameOrder {
            changes.updateValue(nameOrder?.rawValue, forKey: "name_order")
        }
        return changes
    }

    func hasChanges(from summary: ContactSummary) -> Bool {
        !changes(from: summary).isEmpty
    }

    /// The text without spaces around it, nil when nothing is left.
    private static func cleaned(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

/// A country an address can be in, as `GET /api/v1/countries` names it.
struct Country: Hashable, Sendable, Identifiable {
    /// Two letter code.
    let code: String
    let name: String
    /// One of the account's favourite countries, offered first.
    let isFavourite: Bool

    var id: String {
        isFavourite ? "favourite-\(code)" : code
    }
}

/// `GET /api/v1/countries`: the favourites first, then every country.
struct CountriesAnswer: Decodable, Sendable {
    let data: [CountryResource]
}

/// One country of `GET /api/v1/countries`.
struct CountryResource: Decodable, Sendable {
    let code: String
    let name: String
    let favouriteID: FlexibleText?

    enum CodingKeys: String, CodingKey {
        case code, name
        case favouriteID = "favourite_id"
    }
}
