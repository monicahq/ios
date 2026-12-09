// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

// What the dashboard of a vault shows, as the instance answers it: the same four sections as the
// web's dashboard. Every value is `Codable` because the offline copy keeps each section as JSON
// (specs/006-vault-dashboard/research.md, R4).

/// The sections of a vault's dashboard, in the order the screen and the web show them.
enum DashboardSectionKind: String, CaseIterable, Codable, Sendable {
    case timeline
    case attention
    case favourites
    case recent
}

/// One section: how many items it holds in all, and its first rows.
struct DashboardSection: Hashable, Codable, Sendable {
    /// How many rows a section shows.
    static let rowsShown = 3

    let kind: DashboardSectionKind
    /// What the instance counts (`meta.total`); for Recently viewed, the people listed.
    let count: Int
    let entries: DashboardEntries

    /// Whether the section holds more than the rows it shows, which calls for a "See all" link.
    var hasMore: Bool {
        count > min(entries.count, Self.rowsShown)
    }
}

/// The rows of a section, by kind of row.
enum DashboardEntries: Hashable, Codable, Sendable {
    case timeline([TimelineEntry])
    case attention([AttentionEntry])
    case people([PersonEntry])

    var count: Int {
        switch self {
        case let .timeline(entries): entries.count
        case let .attention(entries): entries.count
        case let .people(entries): entries.count
        }
    }

    var isEmpty: Bool {
        switch self {
        case let .timeline(entries): entries.isEmpty
        case let .attention(entries): entries.isEmpty
        case let .people(entries): entries.isEmpty
        }
    }
}

/// A calendar day as the API writes it (`2026-10-09`), without a time or a time zone: a life event
/// or a reminder date falls on a day, wherever the phone is.
struct Day: Hashable, Comparable, Codable, Sendable {
    let year: Int
    let month: Int
    let day: Int

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// A day written `Y-m-d`; nil for anything else, or for a day that does not exist.
    init?(_ text: String) {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              DateComponents(calendar: Self.calendar, year: year, month: month, day: day).isValidDate
        else { return nil }
        self.init(year: year, month: month, day: day)
    }

    /// The day `date` falls on in `calendar` (the phone's, with its time zone).
    init(_ date: Date, calendar: Calendar) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1)
    }

    /// How many days from `self` to `other`: positive when `other` is later.
    func days(to other: Day) -> Int {
        guard let start = date, let end = other.date else { return 0 }
        return Self.calendar.dateComponents([.day], from: start, to: end).day ?? 0
    }

    /// Midnight of the day in UTC, to count days and to format a month or a year.
    var date: Date? {
        Self.calendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    static func < (lhs: Day, rhs: Day) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    /// Gregorian in UTC: days are counted without daylight saving moving them.
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return calendar
    }()
}

/// How precisely the day of a life event is known. Below a day, its day is the first of what is
/// known.
enum DatePrecision: String, Codable, Sendable {
    case day, month, year, decade, unknown
}

/// One life event of the Timeline.
struct TimelineEntry: Hashable, Codable, Sendable, Identifiable {
    let id: String
    let name: String
    let day: Day
    let precision: DatePrecision
    /// The names of the contacts who were there, in order.
    let participants: [String]
}

/// One reminder date of Needs your attention.
struct AttentionEntry: Hashable, Codable, Sendable, Identifiable {
    /// What a reminder date is about.
    enum Subject: Hashable, Codable, Sendable {
        case contact(id: String, name: String)
        /// A group or a record: named, without a face.
        case other(name: String)

        var name: String {
            switch self {
            case let .contact(_, name), let .other(name): name
            }
        }
    }

    enum Category: String, Codable, Sendable {
        case overdue, today, upcoming
    }

    let id: String
    let name: String
    let subject: Subject?
    let day: Day
    let category: Category
}

/// One contact of Favourite people or Recently viewed.
struct PersonEntry: Hashable, Codable, Sendable, Identifiable {
    let id: String
    let name: String
    /// When their page was last opened; nil when never.
    let viewedAt: Date?
    /// Whether the instance holds a photo. Only its presence is kept, never an address nor bytes.
    let hasPhoto: Bool

    /// The face drawn for the person: with the address of their photo under `base` (the instance
    /// address) when they have one and `base` is given, initials otherwise.
    func face(vaultID: String, base: String?) -> Face {
        guard hasPhoto, let base else { return Face(id: id, name: name) }
        let vault = vaultID.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? vaultID
        let contact = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        return Face(id: id, name: name, avatarURL: URL(string: "\(base)/api/v1/vaults/\(vault)/contacts/\(contact)/avatar"))
    }
}

// MARK: Decoding

/// A life event, as `GET /api/v1/vaults/{vault}/life-events` describes it.
struct LifeEventResource: Decodable, Sendable {
    struct Participant: Decodable, Sendable {
        let id: String?
        let name: String
    }

    let id: String
    let attributes: LifeEventAttributes

    /// Nil when its day cannot be read: no row rather than a wrong date.
    var entry: TimelineEntry? {
        guard let day = Day(attributes.happenedOn) else { return nil }
        return TimelineEntry(
            id: id,
            name: attributes.name,
            day: day,
            precision: attributes.datePrecision.flatMap(DatePrecision.init(rawValue:)) ?? .day,
            participants: (attributes.participants ?? []).map(\.name)
        )
    }
}

/// The attributes of a life event the dashboard reads; the others are ignored.
struct LifeEventAttributes: Decodable, Sendable {
    let name: String
    let happenedOn: String
    let datePrecision: String?
    let participants: [LifeEventResource.Participant]?
    /// Where it happened; read by a contact's Timeline only.
    let location: String?
    /// What was written about it; read by a contact's Timeline only.
    let narrative: String?

    enum CodingKeys: String, CodingKey {
        case name, participants, location, narrative
        case happenedOn = "happened_on"
        case datePrecision = "date_precision"
    }
}

/// The attributes of a reminder date the app reads.
struct ReminderDateAttributes: Decodable, Sendable {
    let reminder: String?
    let name: String
    let date: String
    let category: String?
    let subject: ReminderDateResource.Subject?
    /// `remembered` or `forgotten` once answered; nil while waiting.
    let answer: String?
    /// Why the date will not be asked about any more; nil otherwise.
    let cancelledReason: String?

    enum CodingKeys: String, CodingKey {
        case reminder, name, date, category, subject, answer
        case cancelledReason = "cancelled_reason"
    }
}

/// A reminder date, as `GET /api/v1/vaults/{vault}/reminder-occurrences` describes it.
struct ReminderDateResource: Decodable, Sendable {
    struct Subject: Decodable, Sendable {
        let type: String
        let id: String?
        let name: String
    }

    typealias Attributes = ReminderDateAttributes

    /// Null for a date too far off to have been generated yet.
    let id: String?
    let attributes: Attributes

    /// The row, its category read against `today` when the instance does not say; nil when its day
    /// cannot be read.
    func entry(today: Day) -> AttentionEntry? {
        guard let day = Day(attributes.date) else { return nil }
        let subject: AttentionEntry.Subject? = attributes.subject.map { subject in
            if subject.type == "contact", let id = subject.id {
                .contact(id: id, name: subject.name)
            } else {
                .other(name: subject.name)
            }
        }
        let category = attributes.category.flatMap(AttentionEntry.Category.init(rawValue:))
            ?? (day < today ? .overdue : day == today ? .today : .upcoming)
        return AttentionEntry(
            id: id ?? "\(attributes.reminder ?? attributes.name)@\(attributes.date)",
            name: attributes.name,
            subject: subject,
            day: day,
            category: category
        )
    }
}
