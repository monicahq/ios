// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// The answers a contact's page reads, decoded leniently: everything but names and ids is optional,
/// so an answer missing a field still reads. See `specs/009-contact-view/contracts/monica-api.md`.
/// `{"data": …}`: an answer holding one object.
struct ApiDocument<Item: Decodable & Sendable>: Decodable, Sendable {
    let data: Item
}

/// Any JSON value: only its presence matters.
struct AnyPresence: Decodable, Sendable {
    init(from _: any Decoder) throws {}
}

/// The attributes of a contact its page reads; the others are ignored.
struct ContactSummaryAttributes: Decodable, Sendable {
    let name: String
    let avatar: AnyPresence?
    let isFavourite: Bool?
    let isPartial: Bool?
    let isArchived: Bool?
    let isMe: Bool?
    let age: Int?
    let templateName: String?
    /// Unix seconds.
    let lastInteractionAt: TimeInterval?
    /// Unix seconds.
    let updatedAt: TimeInterval?
    let prefix: String?
    let firstName: String?
    let middleName: String?
    let lastName: String?
    let suffix: String?
    let nameOrder: NameOrder?
    let nickname: String?
    let maidenName: String?
    let nameRepresentations: [NameRepresentation]?
    let structureVersionID: Int?
    enum CodingKeys: String, CodingKey {
        case name, avatar, age, prefix, suffix, nickname
        case firstName = "first_name"
        case middleName = "middle_name"
        case lastName = "last_name"
        case nameOrder = "name_order"
        case maidenName = "maiden_name"
        case nameRepresentations = "name_representations"
        case structureVersionID = "structure_version_id"
        case isFavourite = "is_favourite"
        case isPartial = "is_partial"
        case isArchived = "is_archived"
        case isMe = "is_me"
        case templateName = "template_name"
        case lastInteractionAt = "last_interaction_at"
        case updatedAt = "updated_at"
    }
}

/// Request 1: `GET /api/v1/vaults/{v}/contacts/{c}`.
struct ContactSummaryResource: Decodable, Sendable {
    let id: String
    let attributes: ContactSummaryAttributes

    var summary: ContactSummary {
        ContactSummary(
            id: id,
            name: attributes.name,
            hasPhoto: attributes.avatar != nil,
            isFavourite: attributes.isFavourite ?? false,
            isPartial: attributes.isPartial ?? false,
            isArchived: attributes.isArchived ?? false,
            isMe: attributes.isMe ?? false,
            age: attributes.age,
            templateName: attributes.templateName,
            lastInTouch: attributes.lastInteractionAt.map { Date(timeIntervalSince1970: $0) },
            updatedAt: attributes.updatedAt.map { Date(timeIntervalSince1970: $0) },
            prefix: attributes.prefix,
            firstName: attributes.firstName,
            middleName: attributes.middleName,
            lastName: attributes.lastName,
            suffix: attributes.suffix,
            nameOrder: attributes.nameOrder,
            nickname: attributes.nickname,
            maidenName: attributes.maidenName,
            nameRepresentations: attributes.nameRepresentations,
            structureVersionID: attributes.structureVersionID
        )
    }
}

/// Request 2: `GET /api/v1/vaults/{v}/contacts/{c}/pages`.
struct ContactPagesResource: Decodable, Sendable {
    struct Attributes: Decodable, Sendable {
        let pages: [PageResource]?
    }

    struct PageResource: Decodable, Sendable {
        let id: String
        let key: String?
        let label: String
        let sections: [SectionResource]?
    }

    struct SectionResource: Decodable, Sendable {
        let id: String
        let title: String?
        let fields: [TemplateFieldResource]?
    }

    let attributes: Attributes

    var pages: ContactPages {
        ContactPages(pages: (attributes.pages ?? []).map { page in
            TemplatePage(id: page.id, key: page.key, label: page.label, sections: (page.sections ?? []).map { section in
                TemplateSection(id: section.id, title: section.title ?? "", fields: (section.fields ?? []).map(\.field))
            })
        })
    }
}

/// A JSON string or number, read as text: row ids arrive as integers, values may too.
struct FlexibleText: Decodable, Sendable {
    let text: String

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let text = try? container.decode(String.self) {
            self.text = text
        } else if let number = try? container.decode(Int.self) {
            text = String(number)
        } else {
            text = try String(container.decode(Double.self))
        }
    }
}

/// Request 4: `GET /api/v1/vaults/{v}/contacts/{c}/reminders`.
struct ReminderResource: Decodable, Sendable {
    struct Attributes: Decodable, Sendable {
        let cadence: String?
        let interval: Int?
    }

    let id: String
    let attributes: Attributes

    var `repeat`: ReminderDate.Repeat? {
        guard let cadence = attributes.cadence.flatMap(ReminderDate.Repeat.Cadence.init(rawValue:)) else { return nil }
        return ReminderDate.Repeat(cadence: cadence, interval: max(attributes.interval ?? 1, 1))
    }
}

/// The dates still waiting for an answer, in the instance's order, with how often their reminder
/// comes back (research.md R2).
func contactReminders(dates: [ReminderDateResource], reminders: [ReminderResource], today: Day) -> ContactReminders {
    let repeats = Dictionary(reminders.map { ($0.id, $0.repeat) }, uniquingKeysWith: { first, _ in first })
    let waiting = dates.compactMap { resource -> ReminderDate? in
        guard resource.attributes.answer == nil, resource.attributes.cancelledReason == nil,
              let entry = resource.entry(today: today)
        else { return nil }
        return ReminderDate(
            id: entry.id,
            name: entry.name,
            day: entry.day,
            category: entry.category,
            repeat: resource.attributes.reminder.flatMap { repeats[$0] ?? nil }
        )
    }
    return ContactReminders(dates: waiting)
}

/// One side of a relationship.
struct RelationshipSide: Decodable, Sendable {
    let id: String
    let name: String?
    let isPartial: Bool?
    let role: String?
    /// Only its presence matters: the photo is read at the contact's avatar address. Absent from an
    /// instance that does not send it yet.
    let avatar: AnyPresence?

    enum CodingKeys: String, CodingKey {
        case id, name, role, avatar
        case isPartial = "is_partial"
    }
}

/// The attributes of a relationship the page reads.
struct RelationshipAttributes: Decodable, Sendable {
    let relationshipType: RelationshipResource.TypeReference?
    let status: String?
    let contactA: RelationshipSide
    let contactB: RelationshipSide

    enum CodingKeys: String, CodingKey {
        case status
        case relationshipType = "relationship_type"
        case contactA = "contact_a"
        case contactB = "contact_b"
    }
}

/// Request 5: `GET /api/v1/vaults/{v}/contacts/{c}/relationships`.
struct RelationshipResource: Decodable, Sendable {
    struct TypeReference: Decodable, Sendable {
        let id: String
        let name: String?
    }

    let id: String
    let attributes: RelationshipAttributes
}

/// The attributes of a relationship type the page reads.
struct RelationshipTypeAttributes: Decodable, Sendable {
    let systemBehavior: String?

    enum CodingKeys: String, CodingKey {
        case systemBehavior = "system_behavior"
    }
}

/// Request 6: `GET /api/v1/relationship-types`.
struct RelationshipTypeResource: Decodable, Sendable {
    let id: String
    let attributes: RelationshipTypeAttributes

    var behaviour: Relation.Behaviour {
        switch attributes.systemBehavior {
        case "genealogy_parentage": .parentage
        case "romantic": .romantic
        default: .none
        }
    }
}

/// The contact's links, each with its type's behaviour and the other person (research.md R4).
func contactRelationships(
    contactID: String,
    relationships: [RelationshipResource],
    types: [RelationshipTypeResource]
) -> ContactRelationships {
    let behaviours = Dictionary(types.map { ($0.id, $0.behaviour) }, uniquingKeysWith: { first, _ in first })
    return ContactRelationships(relationships: relationships.map { resource in
        let attributes = resource.attributes
        let holdsA = attributes.contactA.id == contactID
        let other = holdsA ? attributes.contactB : attributes.contactA
        return Relation(
            id: resource.id,
            typeName: attributes.relationshipType?.name ?? "",
            behaviour: attributes.relationshipType.flatMap { behaviours[$0.id] } ?? .none,
            status: attributes.status == "ended" ? .ended : .current,
            other: Related(
                id: other.id,
                name: other.name ?? "",
                isPartial: other.isPartial ?? false,
                role: other.role,
                hasPhoto: other.avatar != nil && other.isPartial != true
            ),
            contactHoldsRoleA: holdsA
        )
    })
}

/// The attributes of a membership the page reads.
struct MembershipAttributes: Decodable, Sendable {
    let group: MembershipResource.Group
    let joinedOn: String?
    let leftOn: String?
    let isCurrent: Bool?

    enum CodingKeys: String, CodingKey {
        case group
        case joinedOn = "joined_on"
        case leftOn = "left_on"
        case isCurrent = "is_current"
    }
}

/// Request 7: `GET /api/v1/vaults/{v}/contacts/{c}/groups`.
struct MembershipResource: Decodable, Sendable {
    struct Group: Decodable, Sendable {
        let name: String
    }

    let id: String
    let attributes: MembershipAttributes

    var membership: Membership {
        let leftOn = attributes.leftOn.flatMap(Day.init)
        return Membership(
            id: id,
            groupName: attributes.group.name,
            joinedOn: attributes.joinedOn.flatMap(Day.init),
            leftOn: leftOn,
            isCurrent: attributes.isCurrent ?? (leftOn == nil)
        )
    }
}

/// `{"data": [...]}`, a list without paging.
struct ApiList<Item: Decodable & Sendable>: Decodable, Sendable {
    let items: [Item]

    enum CodingKeys: String, CodingKey {
        case data
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        items = try container.decode([LossyItem<Item>].self, forKey: .data).compactMap(\.value)
    }
}

/// An item that decodes to nil instead of throwing.
private struct LossyItem<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: any Decoder) throws {
        value = try? Value(from: decoder)
    }
}

/// One slice of `GET …/life-event-slices?contact=`: `count` is the contact's, `total` (ignored) the
/// vault's. See `specs/015-contact-timeline/contracts/monica-api.md`.
struct TimelineSliceResource: Decodable, Hashable, Sendable {
    let slice: String
    /// How many of the contact's life events the slice holds (`count`).
    let lifeEvents: Int

    enum CodingKeys: String, CodingKey {
        case slice
        case lifeEvents = "count"
    }
}

extension TimelineCounts {
    /// Upcoming, past and each year holding one of the contact's life events; other slices dropped.
    init(_ slices: [TimelineSliceResource]) {
        self.init()
        for resource in slices {
            switch TimelineSlice(queryValue: resource.slice) {
            case .upcoming: upcoming = resource.lifeEvents
            case .past: past = resource.lifeEvents
            case let .year(year) where resource.lifeEvents > 0: years[year] = resource.lifeEvents
            case .year, nil: break
            }
        }
    }
}

extension LifeEventResource {
    /// The life event as a contact's Timeline shows it, without the contact among the others.
    func event(contactID: String) -> TimelineEvent {
        TimelineEvent(
            id: id,
            title: attributes.name,
            day: Day(attributes.happenedOn),
            precision: attributes.datePrecision.flatMap(DatePrecision.init(rawValue:)) ?? .day,
            place: attributes.location?.nonBlank,
            note: attributes.narrative?.nonBlank,
            others: (attributes.participants ?? []).filter { $0.id != contactID }.map(\.name)
        )
    }
}

private extension String {
    var nonBlank: String? {
        trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : self
    }
}
