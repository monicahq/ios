import Foundation

// What the page derives from the parts the instance answered, without formatting a value: whether
// a field holds something, how many a page holds, what a field shows, the links it opens and how the
// contact can be reached. See `specs/009-contact-view/data-model.md` and `research.md`, R3 to R5.

extension TemplateField {
    /// What a field shows.
    enum Shown: Equatable {
        /// Sensitive, and the app's token cannot read it.
        case hidden
        case notRecorded
        case text(String)
        case file(String)
        case rows([FieldRow])
    }

    /// A value, a file or at least one row.
    var isFilled: Bool {
        value?.isEmpty == false || fileName?.isEmpty == false || rows?.isEmpty == false
    }

    var shown: Shown {
        if isHidden {
            return .hidden
        }
        if let rows, !rows.isEmpty {
            return .rows(rows)
        }
        if let value, !value.isEmpty {
            return .text(value)
        }
        if let fileName, !fileName.isEmpty {
            return .file(fileName)
        }
        return .notRecorded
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
}

extension TemplatePage {
    /// How many fields of the page are filled, as the web counts a tab; nil for none.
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

/// A web address the page opens: only `http` and `https`.
func webLink(_ value: String) -> URL? {
    let value = value.trimmingCharacters(in: .whitespacesAndNewlines)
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
