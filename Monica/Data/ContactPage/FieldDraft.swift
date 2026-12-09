// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

// A section being edited: each field's stored value beside the value typed, what is sent, and what
// is checked before sending. Pure values, decided without a view. See
// `specs/016-contact-section-edit/data-model.md` and `research.md`, R2, R5, R6, R7 and R11.

/// A field of the section, or a sub-field of a repeater's row.
struct FieldPath: Hashable, Sendable {
    let fieldID: String
    var row: Int?
    var childID: String?

    /// The field a key of the instance's refusal names (`fields.118`, `fields.118.postal_code`,
    /// `fields.150.1.values.151`, `labels.118`, `reminders.121.time`...); nil for the bare `fields`
    /// and any key naming no field.
    static func from(errorKey key: String) -> FieldPath? {
        let parts = key.split(separator: ".").map(String.init)
        let keys = ["fields", "labels", "label_wordings", "new_choices", "year_is_unknown", "month_is_unknown", "reminders"]
        guard parts.count >= 2, keys.contains(parts[0]) else { return nil }
        if parts[0] == "fields", parts.count >= 5, parts[3] == "values", let row = Int(parts[2]) {
            return FieldPath(fieldID: parts[1], row: row, childID: parts[4])
        }
        return FieldPath(fieldID: parts[1])
    }
}

/// Why a field shows read only in the editor.
enum ReadOnlyReason: Hashable, Sendable {
    /// Sensitive, and the session cannot read it.
    case hidden
    /// An avatar (changed from Edit contact) or a type the app does not know.
    case notHere
    /// The instance does not say what the field accepts (before monicahq/monica#8160).
    case onTheWeb
}

/// A text with the label picked beside it: an email, a phone, an address.
struct LabelChoice: Hashable, Sendable {
    var labelID: Int?
    var wording = ""
}

/// The choices of a multiple choice: the items picked, and wordings to add to its list.
struct ChoiceSet: Hashable, Sendable {
    var ids: [Int] = []
    var new: [String] = []

    /// Picks or unpicks `id`, keeping the list's order. A choice switched off can be unpicked but
    /// not picked again.
    func toggling(_ id: Int, in items: [OfferedItem]) -> ChoiceSet {
        var copy = self
        if ids.contains(id) {
            copy.ids.removeAll { $0 == id }
        } else if items.contains(where: { $0.id == id && $0.isActive }) {
            let picked = Set(ids + [id])
            copy.ids = items.map(\.id).filter(picked.contains)
        }
        return copy
    }

    /// Adds a wording to the list; one naming an offered item picks that item instead, as the
    /// instance would.
    func adding(_ wording: String, in items: [OfferedItem]) -> ChoiceSet {
        let trimmed = wording.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return self }
        if let item = items.first(where: { $0.label.compare(trimmed, options: .caseInsensitive) == .orderedSame }) {
            return ids.contains(item.id) ? self : toggling(item.id, in: items)
        }
        guard !new.contains(where: { $0.compare(trimmed, options: .caseInsensitive) == .orderedSame }) else { return self }
        var copy = self
        copy.new.append(trimmed)
        return copy
    }

    func removingNew(_ wording: String) -> ChoiceSet {
        var copy = self
        copy.new.removeAll { $0 == wording }
        return copy
    }
}

/// An address being typed.
struct AddressDraft: Hashable, Sendable {
    var street = ""
    var extended = ""
    var poBox = ""
    var city = ""
    var region = ""
    var postalCode = ""
    /// Two letter code, or empty.
    var country = ""
    /// A place that is not on the list, written as typed.
    var countryName = ""
    var label = LabelChoice()

    /// The parts as the save takes them, in the API's keys.
    var object: JSONValue {
        var parts: [String: JSONValue] = [
            "po_box": .string(poBox), "extended": .string(extended), "street": .string(street), "city": .string(city),
            "region": .string(region), "postal_code": .string(postalCode), "country": .string(country),
        ]
        if !countryName.isEmpty {
            parts["country_name"] = .string(countryName)
        }
        return .object(parts)
    }

    var isEmpty: Bool {
        [street, extended, poBox, city, region, postalCode, country, countryName].allSatisfy {
            $0.trimmingCharacters(in: .whitespaces).isEmpty
        }
    }
}

/// A date's reminder being set.
struct ReminderDraft: Hashable, Sendable {
    var isOn = false
    var cadence = ReminderRepeat.Cadence.yearly
    var interval = 1
    /// HH:MM.
    var time = "09:00"
    var name = ""

    init() {}

    init(_ input: ReminderInput) {
        isOn = true
        cadence = input.cadence
        interval = input.interval
        time = input.time
        name = input.name ?? ""
    }

    var input: ReminderInput {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return ReminderInput(cadence: cadence, interval: max(interval, 1), time: time, timezone: nil, name: trimmed.isEmpty ? nil : trimmed)
    }
}

/// A date being set, with its year possibly unknown and its reminder.
struct DateDraft: Hashable, Sendable {
    var day: Day?
    var yearUnknown = false
    /// Nil when the date takes no reminder.
    var reminder: ReminderDraft?
}

/// A file picked on the phone, sent with the save.
struct PickedFile: Hashable, Sendable {
    let name: String
    let mimeType: String
    let data: Data
}

/// A file field being changed: the file it holds, a file picked to replace it, or its removal.
struct FileDraft: Hashable, Sendable {
    var kept: TemplateFile?
    var picked: PickedFile?
    var removed = false

    var isEmpty: Bool {
        picked == nil && (kept == nil || removed)
    }
}

/// One row of a repeater being edited.
struct RowDraft: Hashable, Sendable, Identifiable {
    /// Its identity on the screen: the instance's id, or one given to a new row.
    let id: String
    /// The instance's id; nil for a new row.
    let rowID: String?
    var items: [DraftItem]
}

/// The value of a field being edited, one case per kind of control.
enum FieldValue: Hashable, Sendable {
    /// Text, long text, url, and an email or phone without a label list.
    case text(String)
    /// An email or a phone with a label list.
    case labelled(String, LabelChoice)
    /// As typed, read for the person's locale when sent.
    case number(String)
    case duration(hours: String, minutes: String)
    case yesNo(Bool?)
    /// A single choice: select, radio.
    case choice(Int?)
    case choices(ChoiceSet)
    case address(AddressDraft)
    case date(DateDraft)
    case relation(RelatedRecord?)
    case file(FileDraft)
    case rows([RowDraft])
}

/// A field the person can change: its stored value and the value typed.
struct EditableField: Hashable, Sendable, Identifiable {
    let field: TemplateField
    let baseline: FieldValue
    var value: FieldValue

    var id: String {
        field.id
    }

    var isChanged: Bool {
        value != baseline
    }
}

/// One element of the section in the editor, in the template's order.
enum DraftItem: Hashable, Sendable, Identifiable {
    case heading(id: String, text: String)
    case help(id: String, text: String)
    case divider(id: String)
    case readOnly(TemplateField, ReadOnlyReason)
    case field(EditableField)

    var id: String {
        switch self {
        case let .heading(id, _), let .help(id, _), let .divider(id): id
        case let .readOnly(field, _): field.id
        case let .field(editable): editable.id
        }
    }

    /// The editable field this item is, if any.
    var editable: EditableField? {
        if case let .field(editable) = self {
            editable
        } else {
            nil
        }
    }

    /// The element `field` is in the editor. `inRow` for a sub-field of a repeater's row, where no
    /// reminder is taken. See research.md R11 for a field whose offer is missing.
    static func make(_ field: TemplateField, inRow: Bool, locale: Locale = .current) -> DraftItem {
        if field.isLayout {
            switch field.type {
            case "heading": return .heading(id: field.id, text: field.label)
            case "divider": return .divider(id: field.id)
            default:
                let text = [field.helpText, field.label].compactMap(\.self).first { !$0.isEmpty } ?? ""
                return .help(id: field.id, text: text)
            }
        }
        if field.isHidden {
            return .readOnly(field, .hidden)
        }
        guard let value = baseline(of: field, inRow: inRow, locale: locale) else {
            return .readOnly(field, knownTypes.contains(field.type) && field.type != "avatar" ? .onTheWeb : .notHere)
        }
        return .field(EditableField(field: field, baseline: value, value: value))
    }

    /// The types the app can edit, given what the field offers.
    static let knownTypes: Set<String> = [
        "text", "textarea", "number", "boolean", "url", "email", "phone", "select", "multiselect", "radio", "date",
        "recurring_date", "duration", "relation", "file", "image", "address", "repeater", "avatar",
    ]

    // swiftlint:disable:next cyclomatic_complexity function_body_length
    private static func baseline(of field: TemplateField, inRow: Bool, locale: Locale) -> FieldValue? {
        let input = field.input
        let offer = field.offer
        let stored = input?.value
        switch field.type {
        case "text", "textarea", "url":
            return .text(stored?.text ?? "")
        case "email", "phone":
            guard let offer, !offer.items.isEmpty else {
                // No label list: the text alone. Without an offer, a value holding a label cannot
                // show its label's choices, so it waits for the web.
                guard input?.labelID == nil || offer != nil else { return nil }
                return .text(stored?.text ?? "")
            }
            return .labelled(stored?.text ?? "", LabelChoice(labelID: input?.labelID, wording: input?.labelWording ?? ""))
        case "number":
            return .number(stored?.number.map { NumberText.format($0, locale: locale) } ?? "")
        case "duration":
            guard let minutes = stored?.number.map({ Int($0) }) else { return .duration(hours: "", minutes: "") }
            return .duration(hours: String(minutes / 60), minutes: String(minutes % 60))
        case "boolean":
            return .yesNo(stored?.bool)
        case "select", "radio":
            guard offer != nil else { return nil }
            return .choice(stored?.number.map { Int($0) })
        case "multiselect":
            guard offer != nil else { return nil }
            return .choices(ChoiceSet(ids: stored?.ints ?? []))
        case "date", "recurring_date":
            var date = DateDraft(day: stored?.text.flatMap(Day.init), yearUnknown: input?.yearIsUnknown ?? false)
            if offer?.takesReminder == true, !inRow {
                date.reminder = field.reminderInput.map(ReminderDraft.init) ?? ReminderDraft()
            }
            return .date(date)
        case "address":
            guard input?.labelID == nil || offer != nil else { return nil }
            let parts = stored?.object ?? [:]
            func part(_ key: String) -> String {
                parts[key]?.text ?? ""
            }
            return .address(AddressDraft(
                street: part("street"), extended: part("extended"), poBox: part("po_box"), city: part("city"),
                region: part("region"), postalCode: part("postal_code"), country: part("country"),
                countryName: part("country_name"),
                label: LabelChoice(labelID: input?.labelID, wording: input?.labelWording ?? "")
            ))
        case "relation":
            guard offer?.relation != nil else { return nil }
            return .relation(field.record)
        case "file", "image":
            guard offer != nil, !inRow else { return nil }
            return .file(FileDraft(kept: field.file))
        case "repeater":
            guard let rowFields = offer?.rowFields, !inRow,
                  !rowFields.contains(where: { ["file", "image", "avatar"].contains($0.type) })
            else { return nil }
            let rows = (field.rows ?? []).map { row in
                RowDraft(id: row.id, rowID: row.id, items: row.fields.map { make($0, inRow: true, locale: locale) })
            }
            return .rows(rows)
        default:
            return nil
        }
    }
}

/// Numbers typed with the person's decimal separator.
enum NumberText {
    static func formatter(_ locale: Locale) -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.maximumFractionDigits = 6
        return formatter
    }

    static func format(_ number: Double, locale: Locale) -> String {
        formatter(locale).string(from: NSNumber(value: number)) ?? String(number)
    }

    static func parse(_ text: String, locale: Locale) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        return formatter(locale).number(from: trimmed)?.doubleValue ?? Double(trimmed)
    }
}

extension Day {
    /// As the API writes a day: `YYYY-MM-DD`.
    var text: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }
}
