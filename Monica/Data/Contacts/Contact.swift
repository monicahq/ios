// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

// The people of a vault, as the People list shows them. See
// `specs/007-contacts-list/data-model.md`, "Domain values".

/// Which people the list shows: the web's three groupings.
enum ContactFilter: String, CaseIterable, Codable, Sendable {
    case all
    case favourites
    case partial

    /// The API's `filter` value. Partial contacts are only in `names-only`.
    var apiValue: String {
        switch self {
        case .all: "all"
        case .favourites: "favourites"
        case .partial: "names-only"
        }
    }
}

/// One person of the People list, as the instance answered it.
struct ContactRow: Hashable, Codable, Sendable, Identifiable {
    let id: String
    /// As the instance writes it; empty for somebody without a name.
    let name: String
    let nickname: String?
    let isFavourite: Bool
    let isPartial: Bool
    /// The person's own contact.
    let isMe: Bool
    /// The first value of the vault's list columns (research.md R3); nil when none holds one.
    let detail: String?
    /// The day they last spoke; nil when never.
    let lastSpoke: Day?
    /// Whether the instance holds a photo. Only its presence is kept, never an address nor bytes.
    let hasPhoto: Bool
    /// The instance's last change of the contact.
    var updatedAt: Date?

    /// The face drawn for the person: with the address of their photo under `base` (the instance
    /// address) when they have one and `base` is given, initials otherwise.
    func face(vaultID: String, base: String?) -> Face {
        PersonEntry(id: id, name: name, viewedAt: nil, hasPhoto: hasPhoto).face(vaultID: vaultID, base: base)
    }
}

/// A person kept in the offline copy, with the vault it belongs to: what the search reads offline
/// (`specs/008-contact-search/data-model.md`, "KeptPerson").
struct KeptPerson: Equatable, Sendable {
    let vaultID: String
    let row: ContactRow
}

/// What one request of the list answers.
struct ContactPage: Equatable, Sendable {
    let rows: [ContactRow]
    /// How many people the filter (and search) holds across every page.
    let total: Int
    let page: Int
}

/// The second line of a row: the first value of the first of the vault's list columns that holds
/// one, "last spoke" aside, which has its own place on the row (research.md R3).
func secondLine(columns: [ContactResource.Column]) -> String? {
    columns
        .filter { $0.source != "last-spoke" }
        .lazy
        .compactMap { $0.values.first { !$0.trimmingCharacters(in: .whitespaces).isEmpty } }
        .first
}

/// The letter a name is filed under in the list's index: its first character without accents nor
/// case ("Élodie" → "E"), when it is a letter of any script; "#" otherwise (research.md R5).
func indexLetter(of name: String, locale: Locale) -> String {
    guard let first = name.trimmingCharacters(in: .whitespacesAndNewlines).first, first.isLetter else { return "#" }
    return String(first).folding(options: [.diacriticInsensitive, .caseInsensitive], locale: locale).uppercased(with: locale)
}

/// Whether a row is found by `query` when searching the copy offline: its name or nickname
/// contains the text, case and accents ignored. Online, the instance's search is used instead.
func matches(_ row: ContactRow, query: String) -> Bool {
    let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !query.isEmpty else { return true }
    let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
    return row.name.range(of: query, options: options) != nil
        || row.nickname?.range(of: query, options: options) != nil
}
