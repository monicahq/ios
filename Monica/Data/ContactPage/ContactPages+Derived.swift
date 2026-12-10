// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

// What the page derives from the parts the instance answered, without formatting a value: whether
// a field holds something, how many a page holds, what a field shows, the links it opens and how the
// contact can be reached. See `specs/009-contact-view/data-model.md` and `research.md`, R3 to R5.

/// What a link value does when tapped.
enum LinkAction: Hashable, Sendable {
    case call, mail, web, directions
}

/// How a field is drawn: every decision the page takes about a field, so the view only switches on
/// it. See `specs/010-contact-page-fields/research.md`, R4.
enum FieldDisplay: Equatable {
    /// Sensitive, and the app's token cannot read it.
    case hidden
    case notRecorded
    /// The instance's text, all its lines; for a date, the reminder that follows it.
    case text(String, reminder: String?)
    case choices([String])
    case link(String, URL, LinkAction)
    case address([String], URL?)
    /// A contact or a record; `opensContactID` when it is a contact of the vault with a page.
    case relation(RelatedRecord, opensContactID: String?)
    case file(TemplateFile)
    case image(TemplateFile)
    case avatar(TemplateFile)
    case rows([FieldRow])
    /// A divider, a heading or a help text: drawn by the section's blocks, never as a field.
    case layout
}

extension TemplateField {
    static let layoutTypes: Set<String> = ["divider", "heading", "help"]

    /// A divider, a heading or a help text: it holds no value.
    var isLayout: Bool {
        storesValue == false || Self.layoutTypes.contains(type)
    }

    /// Holds something to show: a value, a file, a row, a choice, an address or a record.
    var isFilled: Bool {
        guard !isLayout else { return false }
        return value?.isEmpty == false || file != nil || rows?.isEmpty == false || choices?.isEmpty == false
            || addressLines?.isEmpty == false || record != nil
    }

    var display: FieldDisplay {
        if isLayout {
            return .layout
        }
        if isHidden {
            return .hidden
        }
        if let typed = typedDisplay {
            return typed
        }
        // An unknown type, or a detail the instance did not give: its text, as 009 shows it.
        if let value, !value.isEmpty {
            return .text(value, reminder: nil)
        }
        if let file {
            return .text(file.name, reminder: nil)
        }
        return .notRecorded
    }

    /// What the field's own type draws, when its details are there; nil to fall back to its text.
    private var typedDisplay: FieldDisplay? {
        switch type {
        case "repeater":
            if let rows, !rows.isEmpty {
                return .rows(rows)
            }
            return .notRecorded
        case "file": return file.map(FieldDisplay.file)
        case "image": return file.map(FieldDisplay.image)
        case "avatar": return file.map(FieldDisplay.avatar)
        case "multiselect":
            guard let choices, !choices.isEmpty else { return nil }
            return .choices(choices)
        case "phone", "email", "url":
            guard let link, let text = [unlabelledValue, value, rawValue].compactMap(\.self).first(where: { !$0.isEmpty })
            else { return nil }
            return .link(text, link, type == "phone" ? .call : type == "email" ? .mail : .web)
        case "address":
            let lines = (addressLines ?? value?.split(whereSeparator: \.isNewline).map(String.init) ?? [])
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            return lines.isEmpty ? .notRecorded : .address(lines, directionsLink(to: lines))
        case "relation":
            guard let record else { return nil }
            let opens = record.kind == .contact && !record.isPartial ? record.id : nil
            return .relation(record, opensContactID: opens)
        case "date", "recurring_date":
            guard let value, !value.isEmpty else { return nil }
            return .text(value, reminder: reminder?.isEmpty == false ? reminder : nil)
        default:
            return nil
        }
    }

    /// What a phone, an email or a web address opens: `tel:`, `mailto:` or the address itself.
    var link: URL? {
        guard !isHidden, let rawValue else { return nil }
        return switch type {
        case "phone": contactLink(.call, to: rawValue)
        case "email": contactLink(.mail, to: rawValue)
        case "url": webLink(rawValue)
        default: nil
        }
    }

    /// The label above the value: a phone's, an email's or an address's own label in lower case
    /// ("mobile"), else the field's label.
    func rowLabel(locale: Locale) -> String {
        guard let valueLabel = valueLabel?.trimmingCharacters(in: .whitespaces), !valueLabel.isEmpty else { return label }
        return valueLabel.lowercased(with: locale)
    }
}

/// Apple Maps directions to an address, from its lines.
func directionsLink(to lines: [String]) -> URL? {
    guard !lines.isEmpty else { return nil }
    var components = URLComponents()
    components.scheme = "https"
    components.host = "maps.apple.com"
    components.path = "/"
    components.queryItems = [URLQueryItem(name: "daddr", value: lines.joined(separator: ", "))]
    return components.url
}

extension TemplatePage {
    /// How many fields of the page are filled, as the web counts a tab; nil for none. A divider, a
    /// heading or a help text never counts.
    var count: Int? {
        let filled = sections.flatMap(\.fields).count(where: \.isFilled)
        return filled == 0 ? nil : filled
    }
}

/// The first phone and the first email of the contact, as the quick actions use them.
struct Reach: Equatable {
    var phone: String?
    var email: String?
}

extension ContactPages {
    /// The first readable phone and email, in the order of the pages, rows included (research.md R5).
    var reachableBy: Reach {
        var reach = Reach()
        func walk(_ fields: [TemplateField]) {
            for field in fields where !field.isHidden {
                if let raw = field.rawValue?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty {
                    if field.type == "phone", reach.phone == nil {
                        reach.phone = raw
                    } else if field.type == "email", reach.email == nil {
                        reach.email = raw
                    }
                }
                walk((field.rows ?? []).flatMap(\.fields))
            }
        }
        walk(pages.flatMap(\.sections).flatMap(\.fields))
        return reach
    }
}

/// The ways the page offers to reach a contact.
enum ContactAction: Hashable, CaseIterable {
    case call, message, mail, event
}

/// The address an action opens for `value`: `tel:`, `sms:` or `mailto:`; nil for an empty value or
/// the life event action, which opens nothing in the app.
func contactLink(_ action: ContactAction, to value: String) -> URL? {
    let value = value.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !value.isEmpty else { return nil }
    let scheme: String
    let address: String
    switch action {
    case .call, .message:
        scheme = action == .call ? "tel" : "sms"
        // Only what dialling needs: digits, a leading +, and the pause and wait signs.
        address = value.filter { $0.isNumber || "+*#,;".contains($0) }
    case .mail:
        scheme = "mailto"
        address = value.addingPercentEncoding(withAllowedCharacters: .urlUserAllowed.union(["@"])) ?? value
    case .event:
        return nil
    }
    guard !address.isEmpty else { return nil }
    return URL(string: "\(scheme):\(address)")
}

/// A web address the page opens: only `http` and `https`; one written without a scheme
/// ("bing.example.com") opens as `https`.
func webLink(_ value: String) -> URL? {
    var value = value.trimmingCharacters(in: .whitespacesAndNewlines)
    if !value.contains("://"), !value.contains(":"), value.contains("."), !value.contains(" ") {
        value = "https://" + value
    }
    guard let url = URL(string: value), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme), url.host() != nil
    else { return nil }
    return url
}

extension ContactReminders {
    /// The dates overdue or due today: those waiting for an answer now.
    var awaitingCount: Int {
        dates.count { $0.category != .upcoming }
    }

    func dates(in filter: ReminderFilter) -> [ReminderDate] {
        switch filter {
        case .all: dates
        case .overdue: dates.filter { $0.category == .overdue }
        case .today: dates.filter { $0.category == .today }
        case .upcoming: dates.filter { $0.category == .upcoming }
        }
    }
}

extension ContactRelationships {
    /// How many links the contact has, the Relationships tab's count.
    var total: Int {
        relationships.count
    }

    /// The links by type, in the instance's order of types, current ones first in each.
    var byType: [(typeName: String, relations: [Relation])] {
        var types: [(typeName: String, relations: [Relation])] = []
        for relation in relationships {
            if let index = types.firstIndex(where: { $0.typeName == relation.typeName }) {
                types[index].relations.append(relation)
            } else {
                types.append((relation.typeName, [relation]))
            }
        }
        return types.map { type in
            (type.typeName, type.relations.filter { $0.status == .current } + type.relations.filter { $0.status == .ended })
        }
    }

    /// Parents, children and current partners, as the web scopes them (research.md R4).
    var immediateFamily: ImmediateFamily {
        ImmediateFamily(
            parents: relationships.filter { $0.behaviour == .parentage && !$0.contactHoldsRoleA }.map(\.other),
            children: relationships.filter { $0.behaviour == .parentage && $0.contactHoldsRoleA }.map(\.other),
            partners: relationships.filter { $0.behaviour == .romantic && $0.status == .current }.map(\.other)
        )
    }
}

/// The contact's parents, children and current partners, each in the instance's order.
struct ImmediateFamily: Equatable {
    let parents: [Related]
    let children: [Related]
    let partners: [Related]

    var isEmpty: Bool {
        parents.isEmpty && children.isEmpty && partners.isEmpty
    }
}
