// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// One entry of the account log, as `GET /api/v1/logs` describes it. Read only: the log is append
/// only on the instance. See `specs/019-account-logs/data-model.md`.
struct LogEntry: Identifiable, Hashable, Codable, Sendable {
    let id: String
    /// A name, the address of somebody who left, or "The system", written by the instance.
    let author: String
    /// The action's key, such as `vault_created`; any value is accepted.
    let action: String
    /// The entry as a sentence, in the language the request announced.
    let description: String
    /// Nil for what the application did on its own.
    let ipAddress: String?
    let createdAt: Date
}

/// Where an email got to, as the instance sums it up from the moments it knows.
enum EmailDeliveryStatus: String, Hashable, Codable, Sendable {
    case delivered
    /// "On its way": the mail service has not confirmed it yet.
    case sent
    case bounced
    case complained

    /// A value the app does not know reads as on its way: the instance has not confirmed it.
    init(from decoder: any Decoder) throws {
        let value = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue: value) ?? .sent
    }
}

/// One email the instance sent for the account, as `GET /api/v1/emails-sent` describes it.
struct EmailSent: Identifiable, Hashable, Codable, Sendable {
    let id: String
    /// Nil on a record written before the instance kept it.
    let subject: String?
    let emailAddress: String
    let status: EmailDeliveryStatus
    /// Nil on a record written before the instance kept it.
    let sentAt: Date?
    /// The copy sent, HTML without its links; only when one email is read, nil on a list row or when
    /// it was not kept.
    var body: String?
}

/// What the offline copy keeps of Activity: its first page, and how many entries there are in all.
struct KeptActivity: Equatable, Codable, Sendable {
    let entries: [LogEntry]
    let total: Int
}

/// What the offline copy keeps of the emails sent: the most recent ones, and how many in all.
struct KeptEmails: Equatable, Codable, Sendable {
    let emails: [EmailSent]
    let total: Int
}

// MARK: Decoding

/// An entry as the API writes it: `{"type":"log","id":"12","attributes":{…}}`.
struct LogResource: Decodable, Sendable {
    let entry: LogEntry

    private enum CodingKeys: String, CodingKey {
        case id, attributes
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let attributes = try container.decode(LogAttributes.self, forKey: .attributes)
        entry = try LogEntry(
            id: container.decode(String.self, forKey: .id),
            author: attributes.author,
            action: attributes.action,
            description: attributes.description,
            ipAddress: attributes.ipAddress,
            createdAt: Date(timeIntervalSince1970: attributes.createdAt)
        )
    }
}

/// An email as the API writes it, with `body` only when one email is read.
struct EmailSentResource: Decodable, Sendable {
    let email: EmailSent

    private enum CodingKeys: String, CodingKey {
        case id, attributes
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let attributes = try container.decode(EmailSentAttributes.self, forKey: .attributes)
        email = try EmailSent(
            id: container.decode(String.self, forKey: .id),
            subject: attributes.subject,
            emailAddress: attributes.emailAddress,
            status: attributes.deliveryStatus,
            sentAt: attributes.sentAt.map { Date(timeIntervalSince1970: $0) },
            body: attributes.body
        )
    }
}

/// The attributes of a log row the app reads.
private struct LogAttributes: Decodable {
    let author: String
    let action: String
    let description: String
    let ipAddress: String?
    let createdAt: TimeInterval

    enum CodingKeys: String, CodingKey {
        case author, action, description
        case ipAddress = "ip_address"
        case createdAt = "created_at"
    }
}

/// The attributes of an email the app reads.
private struct EmailSentAttributes: Decodable {
    let subject: String?
    let emailAddress: String
    let deliveryStatus: EmailDeliveryStatus
    let sentAt: TimeInterval?
    let body: String?

    enum CodingKeys: String, CodingKey {
        case subject, body
        case emailAddress = "email_address"
        case deliveryStatus = "delivery_status"
        case sentAt = "sent_at"
    }
}
