// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// A contact, as `GET /api/v1/vaults/{vault}/contacts` describes it: only what the dashboard's rows
/// and the People list read. See `specs/007-contacts-list/contracts/monica-api.md`.
struct ContactResource: Decodable {
    /// The photo: only whether there is one matters.
    struct Avatar: Decodable {}

    /// One of the vault's list columns, and what this person holds in it, written as the web
    /// writes it.
    struct Column: Decodable, Equatable {
        let source: String
        let values: [String]
    }

    let id: String
    let attributes: ContactAttributes
    /// What the web's People screen shows beside the name, in the vault's order.
    let columns: [Column]?

    /// The row of the dashboard's Favourite people and Recently viewed.
    var entry: PersonEntry {
        PersonEntry(
            id: id,
            name: attributes.name,
            viewedAt: attributes.lastConsultedAt.map { Date(timeIntervalSince1970: $0) },
            hasPhoto: attributes.avatar != nil
        )
    }

    /// The row of the People list.
    var row: ContactRow {
        ContactRow(
            id: id,
            name: attributes.name,
            nickname: attributes.nickname,
            isFavourite: attributes.isFavourite ?? false,
            isPartial: attributes.isPartial ?? false,
            isMe: attributes.isMe ?? false,
            detail: secondLine(columns: columns ?? []),
            lastSpoke: attributes.lastInteractionAt.map { Day(Date(timeIntervalSince1970: $0), calendar: Day.calendar) },
            hasPhoto: attributes.avatar != nil,
            updatedAt: attributes.updatedAt.map { Date(timeIntervalSince1970: $0) }
        )
    }
}

/// The attributes of a contact the app reads; the others are ignored. Everything but the name is
/// optional, so a row the instance writes without a field still reads.
struct ContactAttributes: Decodable {
    let name: String
    let nickname: String?
    let avatar: ContactResource.Avatar?
    let isFavourite: Bool?
    let isPartial: Bool?
    let isMe: Bool?
    /// Unix seconds.
    let lastConsultedAt: TimeInterval?
    /// Unix seconds of the day of the last life event that counts as being in touch ("Last spoke").
    let lastInteractionAt: TimeInterval?
    /// Unix seconds.
    let updatedAt: TimeInterval?

    enum CodingKeys: String, CodingKey {
        case name, nickname, avatar
        case isFavourite = "is_favourite"
        case isPartial = "is_partial"
        case isMe = "is_me"
        case lastConsultedAt = "last_consulted_at"
        case lastInteractionAt = "last_interaction_at"
        case updatedAt = "updated_at"
    }
}
