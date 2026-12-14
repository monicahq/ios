// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

// What a contact's page shows, as the instance answers it: six parts, each asked, kept and shown on
// its own, as the dashboard's sections are. Every value is `Codable` because the offline copy keeps
// each part as JSON. See `specs/009-contact-view/data-model.md` and `research.md`, R1.

/// The parts of a contact's page.
enum ContactPart: String, CaseIterable, Codable, Sendable {
    case contact
    case pages
    case reminders
    case relationships
    case groups
    case timeline
}

/// One part's value, as the repository answers it and the copy keeps it.
enum ContactPartContent: Hashable, Codable, Sendable {
    case contact(ContactSummary)
    case pages(ContactPages)
    case reminders(ContactReminders)
    case relationships(ContactRelationships)
    case groups(ContactGroups)
    case timeline(ContactTimeline)

    var part: ContactPart {
        switch self {
        case .contact: .contact
        case .pages: .pages
        case .reminders: .reminders
        case .relationships: .relationships
        case .groups: .groups
        case .timeline: .timeline
        }
    }
}

// MARK: contact

/// The header and the facts of the page.
struct ContactSummary: Hashable, Codable, Sendable {
    let id: String
    let name: String
    let hasPhoto: Bool
    let isFavourite: Bool
    let isPartial: Bool
    let isArchived: Bool
    let isMe: Bool
    /// In whole years; nil when the birthday is not known (or is sensitive).
    let age: Int?
    let templateName: String?
    /// The last time something counted as being in touch; nil when never.
    let lastInTouch: Date?
    /// The instance's last change of the contact.
    let updatedAt: Date?

    // What the edit screen changes (`specs/014-contact-edit/data-model.md`). Kept in the copy with the
    // rest, so the edit screen opens offline; nil in a copy written before they were kept.
    var prefix: String?
    var firstName: String?
    var middleName: String?
    var lastName: String?
    var suffix: String?
    var nameOrder: NameOrder?
    var nickname: String?
    var maidenName: String?
    /// Every way the name is written; nil when the instance does not give them (too old).
    var nameRepresentations: [NameRepresentation]?
    /// The template version the page renders from.
    var structureVersionID: Int?

    /// The face drawn for the person: with the address of their photo under `base` when they have
    /// one and `base` is given, initials otherwise.
    func face(vaultID: String, base: String?) -> Face {
        PersonEntry(id: id, name: name, viewedAt: nil, hasPhoto: hasPhoto).face(vaultID: vaultID, base: base)
    }
}

/// Which part of a name comes first; nil leaves it to the reader's language.
enum NameOrder: String, Hashable, Codable, Sendable, CaseIterable {
    case givenFirst = "given_first"
    case familyFirst = "family_first"
}

/// One way of writing a contact's name: 김민지, Kim Min-ji, or how it sounds. See
/// `specs/014-contact-edit/data-model.md`, NameRepresentation.
struct NameRepresentation: Hashable, Codable, Sendable {
    enum Kind: String, Hashable, Codable, Sendable, CaseIterable {
        case written
        case transliteration
        case phonetic
    }

    /// Nil for one not saved yet.
    var id: String?
    var kind: Kind
    var language: String?
    var script: String?
    var phoneticSystem: String?
    var formattedName: String?
    var prefix: String?
    var givenName: String?
    var additionalName: String?
    var familyName: String?
    var suffix: String?
    var nameOrder: NameOrder?
    var isDisplay: Bool

    enum CodingKeys: String, CodingKey {
        case id, kind, language, script, prefix, suffix
        case phoneticSystem = "phonetic_system"
        case formattedName = "formatted_name"
        case givenName = "given_name"
        case additionalName = "additional_name"
        case familyName = "family_name"
        case nameOrder = "name_order"
        case isDisplay = "is_display"
    }
}

// MARK: pages

/// The contact's template pages with what is written on them, formatted by the instance.
struct ContactPages: Hashable, Codable, Sendable {
    let pages: [TemplatePage]
}

struct TemplatePage: Hashable, Codable, Sendable, Identifiable {
    let id: String
    let key: String?
    let label: String
    let sections: [TemplateSection]
}

struct TemplateSection: Hashable, Codable, Sendable, Identifiable {
    let id: String
    let title: String
    let fields: [TemplateField]
}

/// One field of a section. Its type is kept as the instance's text, so a type added later still
/// shows its label and value (009 research.md R3). The details after `rows` came with
/// monicahq/monica#8129: each is nil when the instance does not give it, when the field is hidden,
/// and in a copy kept by an earlier version of the app, which then shows `value` as before
/// (`specs/010-contact-page-fields/data-model.md`).
struct TemplateField: Hashable, Codable, Sendable, Identifiable {
    let id: String
    let label: String
    let type: String
    /// Sensitive, and the app's token cannot read it: nothing else is given.
    let isHidden: Bool
    /// As the contact page shows it, in the person's formats; nil when the field holds nothing.
    let value: String?
    /// The raw number or address, for a phone, an email or a link only: what dialling or writing
    /// takes, without the label the value carries.
    let rawValue: String?
    /// For a file, an image or an avatar: the file it holds.
    let file: TemplateFile?
    /// For a repeating field: its rows, in order; nil for any other field.
    let rows: [FieldRow]?
    /// False for a divider, a heading and a help text, which only shape the page; nil means true.
    var storesValue: Bool?
    /// For a help text, the words it shows.
    var helpText: String?
    /// For a multiple choice, the labels picked, in their list's order.
    var choices: [String]?
    /// For an address, its lines in the layout of its country.
    var addressLines: [String]?
    /// For a date, what the active reminder following it does, in the contact page's words.
    var reminder: String?
    /// For a relation, who or what it points to.
    var record: RelatedRecord?
    /// For a phone, an email or an address: the words of its own label ("Mobile").
    var valueLabel: String?
    /// For a phone, an email or an address: `value` without its label.
    var unlabelledValue: String?
    /// The details after this came with monicahq/monica#8160, for editing a section; nil the same way
    /// (`specs/016-contact-section-edit/data-model.md`).
    /// Whether the field has to hold a value.
    var isRequired: Bool?
    /// The value in the shape the section save takes back; nil when empty, a file or a repeater.
    var input: FieldInput?
    /// What the field accepts; nil for a layout element, an avatar, a hidden field and before #8160.
    var offer: FieldOffer?
    /// The active reminder of a date, in the shape the save takes back.
    var reminderInput: ReminderInput?
}

/// Who or what a relation field points to.
struct RelatedRecord: Hashable, Codable, Sendable {
    enum Kind: Hashable, Codable, Sendable {
        case contact
        case entity
        case other(String)

        init(_ type: String) {
            switch type {
            case "contact": self = .contact
            case "entity": self = .entity
            default: self = .other(type)
            }
        }
    }

    let kind: Kind
    let id: String
    let name: String
    /// A contact's initials and face colour, as People shows them.
    let initials: String?
    let colour: String?
    /// A contact known only by name: it has no page to open.
    let isPartial: Bool
    /// For another kind of record: the name of its kind ("Organization").
    let entityType: String?
}

/// A file held by a field of the contact.
struct TemplateFile: Hashable, Codable, Sendable {
    let id: String
    let name: String
    let mimeType: String?
    /// In bytes.
    let size: Int?
    /// Where the API serves its bytes to the session; nil on an instance older than #8129.
    let content: URL?
}

/// One row of a repeating field.
struct FieldRow: Hashable, Codable, Sendable, Identifiable {
    let id: String
    let fields: [TemplateField]
}

// MARK: reminders

/// The reminder dates of the contact still waiting for an answer.
struct ContactReminders: Hashable, Codable, Sendable {
    let dates: [ReminderDate]
}

/// How often a reminder comes back.
struct ReminderRepeat: Hashable, Codable, Sendable {
    enum Cadence: String, Codable, Sendable, CaseIterable {
        case once, weekly, monthly, yearly
    }

    let cadence: Cadence
    /// Every how many weeks, months or years; 1 for every one.
    let interval: Int
}

struct ReminderDate: Hashable, Codable, Sendable, Identifiable {
    typealias Repeat = ReminderRepeat

    let id: String
    let name: String
    let day: Day
    let category: AttentionEntry.Category
    /// Nil when the reminder it belongs to is not known.
    let `repeat`: Repeat?
}

/// The segments of the Reminders block.
enum ReminderFilter: String, CaseIterable, Codable, Sendable {
    case all, overdue, today, upcoming
}

// MARK: relationships

/// Every link between the contact and somebody else of the vault.
struct ContactRelationships: Hashable, Codable, Sendable {
    let relationships: [Relation]
}

struct Relation: Hashable, Codable, Sendable, Identifiable {
    /// What a relationship type stands for, as the instance names it (`system_behavior`): never
    /// translated nor renamed, unlike the type's name.
    enum Behaviour: String, Codable, Sendable {
        case parentage, romantic, none
    }

    enum Status: String, Codable, Sendable {
        case current, ended
    }

    let id: String
    let typeName: String
    let behaviour: Behaviour
    let status: Status
    /// The side that is not the contact.
    let other: Related
    /// Whether the contact is `contact_a` (the parent, for a parentage type).
    let contactHoldsRoleA: Bool
}

/// Somebody linked to the contact.
struct Related: Hashable, Codable, Sendable, Identifiable {
    let id: String
    let name: String
    /// Named only, without a page of their own.
    let isPartial: Bool
    /// What they are to the contact ("father", "partner"); nil when the type gives no role.
    let role: String?
    /// Whether the instance holds a photo of them. Only its presence is kept, never an address nor
    /// bytes; false in a copy written before it was kept.
    var hasPhoto = false

    enum CodingKeys: String, CodingKey {
        case id, name, isPartial, role, hasPhoto
    }
}

extension Related {
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        name = try values.decode(String.self, forKey: .name)
        isPartial = try values.decode(Bool.self, forKey: .isPartial)
        role = try values.decodeIfPresent(String.self, forKey: .role)
        hasPhoto = try values.decodeIfPresent(Bool.self, forKey: .hasPhoto) ?? false
    }
}

// MARK: groups

struct ContactGroups: Hashable, Codable, Sendable {
    let memberships: [Membership]
}

struct Membership: Hashable, Codable, Sendable, Identifiable {
    let id: String
    let groupName: String
    let joinedOn: Day?
    let leftOn: Day?
    let isCurrent: Bool
}

// MARK: timeline

/// The latest past life events of the contact.
struct ContactTimeline: Hashable, Codable, Sendable {
    /// How many the Timeline block asks for.
    static let rowsShown = 5

    let events: [TimelineEvent]
    /// How many past ones there are in all.
    let total: Int
    /// How many are dated today or later, which the block does not show.
    let upcoming: Int

    init(events: [TimelineEvent], total: Int, upcoming: Int = 0) {
        self.events = events
        self.total = total
        self.upcoming = upcoming
    }

    /// A copy kept before upcoming life events were counted reads as none.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        events = try container.decode([TimelineEvent].self, forKey: .events)
        total = try container.decode(Int.self, forKey: .total)
        upcoming = try container.decodeIfPresent(Int.self, forKey: .upcoming) ?? 0
    }

    /// Whether the whole timeline holds more than the block shows: older past life events, or
    /// upcoming ones (`specs/015-contact-timeline/research.md`, R6).
    var hasMore: Bool {
        total > events.count || upcoming > 0
    }

    /// The events by year, newest year first, in the instance's order within a year. Events without
    /// a readable day come last, under a nil year.
    var byYear: [(year: Int?, events: [TimelineEvent])] {
        timelineYears(events)
    }
}

struct TimelineEvent: Hashable, Codable, Sendable, Identifiable {
    let id: String
    let title: String
    let day: Day?
    let precision: DatePrecision
    let place: String?
    let note: String?
    /// The names of the people who were there besides the contact, in order.
    let others: [String]
}
