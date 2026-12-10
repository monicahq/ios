// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// The signed-in person as `GET /api/v1/me` describes them, with what their profile page needs. See
/// `specs/017-settings-menu-profile/data-model.md`. Kept as JSON in the offline copy, without the
/// photo itself.
struct Profile: Codable, Equatable, Sendable {
    var firstName: String
    var lastName: String
    var email: String
    /// False after a change, until the new address is confirmed from its inbox.
    var emailVerified: Bool
    var nameOrder: String?
    var hasPhoto: Bool
    /// An account that signs in only with a passkey or single sign-on has none, and cannot change its
    /// address or be deleted from the app.
    var hasPassword: Bool
    var uploadsAvailable: Bool
    var hasSubscription: Bool
    /// Where the 96 pixel photo is read; nil without a photo.
    var photoAddress: URL?
    var updatedAt: Date?
    /// How the account reads to them; nil in a copy kept before the app read it.
    var preferences: AccountPreferences?

    /// Their name in the order they chose on the web.
    var name: String {
        let parts = nameOrder == "family_first" ? [lastName, firstName] : [firstName, lastName]
        return parts.filter { !$0.isEmpty }.joined(separator: " ")
    }

    var initials: String? {
        personInitials(name)
    }
}

/// `{ "data": { "attributes": …, "links": { "photo": … } } }`, the answer of `/api/v1/me` and of every
/// change of the profile. A field an older instance does not send reads as "not offered", so the app
/// never shows an action the instance cannot do.
struct ProfileDocument: Decodable {
    let profile: Profile

    private struct Resource: Decodable {
        let attributes: ProfileAttributes
        let links: Links?
    }

    private struct Links: Decodable {
        let photo: String?
    }

    private enum CodingKeys: String, CodingKey {
        case data
    }

    init(from decoder: any Decoder) throws {
        let data = try decoder.container(keyedBy: CodingKeys.self).decode(Resource.self, forKey: .data)
        let attributes = data.attributes
        let hasPhoto = attributes.hasPhoto ?? false
        profile = Profile(
            firstName: attributes.firstName,
            lastName: attributes.lastName,
            email: attributes.email,
            emailVerified: attributes.emailVerified ?? true,
            nameOrder: attributes.nameOrder,
            hasPhoto: hasPhoto,
            hasPassword: attributes.hasPassword ?? false,
            uploadsAvailable: attributes.uploadsAvailable ?? false,
            hasSubscription: attributes.hasSubscription ?? false,
            photoAddress: hasPhoto ? data.links?.photo.flatMap(URL.init(string:)) : nil,
            updatedAt: attributes.updatedAt.map { Date(timeIntervalSince1970: $0) },
            preferences: AccountPreferences(
                locale: attributes.locale,
                timeFormat: attributes.timeFormat.flatMap(TimeFormat.init) ?? .twentyFour,
                dateFormat: attributes.dateFormat.flatMap(DateFormat.init),
                numberFormat: attributes.numberFormat.flatMap(NumberFormat.init),
                usesReadableAddresses: attributes.usesReadableAddresses,
                showsVaultList: attributes.showsVaultList ?? true,
                timezone: attributes.timezone ?? "UTC"
            )
        )
    }
}

/// The fields of `GET /api/v1/me`.
private struct ProfileAttributes: Decodable {
    let firstName: String
    let lastName: String
    let email: String
    let emailVerified: Bool?
    let nameOrder: String?
    let hasPhoto: Bool?
    let hasPassword: Bool?
    let uploadsAvailable: Bool?
    let hasSubscription: Bool?
    let updatedAt: TimeInterval?
    let locale: String?
    let timezone: String?
    let timeFormat: String?
    let dateFormat: String?
    let numberFormat: String?
    /// Absent before monicahq/monica#8176.
    let usesReadableAddresses: Bool?
    let showsVaultList: Bool?

    enum CodingKeys: String, CodingKey {
        case firstName = "first_name"
        case lastName = "last_name"
        case email
        case emailVerified = "email_verified"
        case nameOrder = "name_order"
        case hasPhoto = "has_photo"
        case hasPassword = "has_password"
        case uploadsAvailable = "uploads_available"
        case hasSubscription = "has_subscription"
        case updatedAt = "updated_at"
        case locale
        case timezone
        case timeFormat = "time_format"
        case dateFormat = "date_format"
        case numberFormat = "number_format"
        case usesReadableAddresses = "uses_readable_addresses"
        case showsVaultList = "shows_vault_list"
    }
}
