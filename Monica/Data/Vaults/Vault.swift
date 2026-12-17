// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// A compartment of the account, as the list of vaults shows it. Only what the app shows is kept;
/// the slug is not, since it changes when the vault is renamed.
struct Vault: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let description: String?
    let colour: VaultColour
    let isDefault: Bool
    let contactCount: Int
    /// When the instance last changed it, kept with the offline copy to notice later that the
    /// instance changed a vault edited offline.
    var updatedAt: Date?
    /// When the person last opened it on the web; nil when never, or when the instance does not say.
    var lastVisitedAt: Date?
    /// Up to four of its newest contacts, as the instance chose them. Nil when the instance does not
    /// say (before Monica PR #8062), which draws the card without the details.
    var faces: [Face]?
    /// Dates awaiting an answer before the reader's month ends, overdue ones included; nil when the
    /// instance does not say.
    var upcomingReminderCount: Int?

    /// The letter on the vault's square.
    var initial: String {
        vaultInitial(name)
    }

    /// The description when there is something to show.
    var shownDescription: String? {
        guard let description, !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return description
    }
}

/// One of the newest contacts of a vault, shown on its card.
struct Face: Hashable, Sendable {
    let id: String
    let name: String
    /// The API address of its small photo, which answers only to the session's token; nil without a
    /// photo, and nil when read from the offline copy, which keeps no address (a view model gives it
    /// back to a face whose photo the phone holds).
    var avatarURL: URL?
}

/// The eight colours a vault can have, in the order the web offers them. The raw value is what the
/// API sends and accepts.
enum VaultColour: String, CaseIterable, Sendable {
    case blue = "#3f5fd0"
    case green = "#4f8a49"
    case ochre = "#9a6a24"
    case rust = "#9a3f2b"
    case violet = "#6b4fa8"
    case teal = "#2f7f86"
    case rose = "#a8447a"
    case graphite = "#4a4a52"

    /// A colour from the API. One the app does not know (added to the server later) is drawn
    /// neutral rather than refused.
    init(server value: String) {
        self = VaultColour(rawValue: value.lowercased()) ?? .graphite
    }
}

/// What the person typed to create a vault.
struct NewVault: Equatable, Sendable {
    var name: String
    var description: String?
    var colour: VaultColour
    var makeDefault: Bool

    /// The body of `POST /api/v1/vaults`: the name trimmed, no blank description, `is_default`
    /// only when asked, and never a template (the account's default one is used).
    func json() -> Data {
        var body: [String: Any] = [
            "name": name.trimmingCharacters(in: .whitespacesAndNewlines),
            "colour": colour.rawValue,
        ]
        if let description = description?.trimmingCharacters(in: .whitespacesAndNewlines), !description.isEmpty {
            body["description"] = description
        }
        if makeDefault {
            body["is_default"] = true
        }
        return (try? JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])) ?? Data()
    }
}

// MARK: Decoding

/// A vault as the API describes it (a JSON:API resource).
struct VaultResource: Decodable {
    let id: String
    let attributes: VaultAttributes

    var vault: Vault {
        Vault(
            id: id,
            name: attributes.name,
            description: attributes.description,
            colour: VaultColour(server: attributes.colour),
            isDefault: attributes.isDefault,
            contactCount: attributes.contactCount,
            updatedAt: attributes.updatedAt.map { Date(timeIntervalSince1970: $0) },
            lastVisitedAt: attributes.lastVisitedAt.map { Date(timeIntervalSince1970: $0) },
            faces: attributes.faces?.map(\.face),
            upcomingReminderCount: attributes.upcomingReminderCount
        )
    }
}

/// The attributes of a vault the app reads; the others are ignored.
struct VaultAttributes: Decodable {
    let name: String
    let description: String?
    let colour: String
    let isDefault: Bool
    let contactCount: Int
    /// Unix seconds.
    let updatedAt: TimeInterval?
    /// Unix seconds. This and the next two are absent before Monica PR #8062.
    let lastVisitedAt: TimeInterval?
    let faces: [FaceAttributes]?
    let upcomingReminderCount: Int?

    enum CodingKeys: String, CodingKey {
        case name, description, colour, faces
        case isDefault = "is_default"
        case contactCount = "contact_count"
        case updatedAt = "updated_at"
        case lastVisitedAt = "last_visited_at"
        case upcomingReminderCount = "upcoming_reminder_count"
    }
}

/// One face of a vault, as the API describes it.
struct FaceAttributes: Decodable {
    let id: String
    let name: String
    let avatarURL: String?

    enum CodingKeys: String, CodingKey {
        case id, name
        case avatarURL = "avatar_url"
    }

    /// An address that is not an absolute web address is dropped: the face shows initials.
    var face: Face {
        let url = avatarURL.flatMap(URL.init(string:))
        let isWeb = url?.scheme == "https" || url?.scheme == "http"
        return Face(id: id, name: name, avatarURL: isWeb && url?.host() != nil ? url : nil)
    }
}

/// One page of `GET /api/v1/vaults`.
struct VaultPage: Decodable {
    struct Meta: Decodable {
        let total: Int
    }

    let data: [VaultResource]
    let meta: Meta
}

/// `{ "data": <vault> }`, the answer for one vault.
struct OneVault: Decodable {
    let data: VaultResource
}
