// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

// The vault search, people only. See `specs/008-contact-search/data-model.md`, "Domain values".

/// Where to search: the vault the search was opened from, or every vault of the account. The raw
/// value is the API's `scope`.
enum SearchScope: String, CaseIterable, Sendable {
    case vault
    case account
}

/// One person the search found.
struct PersonFound: Hashable, Sendable, Identifiable {
    let id: String
    /// As the instance writes it; may be empty for a partial contact.
    let name: String
    let vaultID: String
    /// Empty when unknown (offline, a vault never listed).
    let vaultName: String
    let isArchived: Bool
    /// Where the words were found; nil when the name holds them, and always nil offline.
    let matched: Match?
}

/// The value the words were found in.
struct Match: Hashable, Sendable {
    /// The label of the value, or of the link.
    let label: String
    /// The value's text; nil for a link or a sensitive value.
    let excerpt: String?
}

/// What one request of the search answers.
struct SearchPage: Equatable, Sendable {
    let people: [PersonFound]
    /// How many people were found across every page.
    let total: Int
    /// The page to ask next; nil on the last one.
    let nextPage: Int?
}
