// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// What a section save sends: only what changed. See `contracts/monica-api.md`, §2.
struct SectionChanges: Hashable, Sendable {
    var fields: [String: JSONValue] = [:]
    var labels: [String: Int?] = [:]
    var labelWordings: [String: String?] = [:]
    var yearIsUnknown: [String: Bool] = [:]
    var newChoices: [String: [String]] = [:]
    var reminders: [String: ReminderInput?] = [:]
    /// Files picked, sent as parts of a multipart body.
    var files: [String: PickedFile] = [:]
    /// File fields emptied, sent as empty parts of a multipart body.
    var removedFiles: Set<String> = []

    var isEmpty: Bool {
        fields.isEmpty && labels.isEmpty && labelWordings.isEmpty && yearIsUnknown.isEmpty && newChoices.isEmpty
            && reminders.isEmpty && files.isEmpty && removedFiles.isEmpty
    }

    /// A file can reach the instance only in a multipart body (research.md R8).
    var needsMultipart: Bool {
        !files.isEmpty || !removedFiles.isEmpty
    }

    /// The JSON body: empty keys left out, nulls kept.
    var body: JSONValue {
        var body: [String: JSONValue] = [:]
        if !fields.isEmpty {
            body["fields"] = .object(fields)
        }
        if !labels.isEmpty {
            body["labels"] = .object(labels.mapValues { $0.map(JSONValue.init) ?? .null })
        }
        if !labelWordings.isEmpty {
            body["label_wordings"] = .object(labelWordings.mapValues { $0.map(JSONValue.string) ?? .null })
        }
        if !yearIsUnknown.isEmpty {
            body["year_is_unknown"] = .object(yearIsUnknown.mapValues(JSONValue.bool))
        }
        if !newChoices.isEmpty {
            body["new_choices"] = .object(newChoices.mapValues { .array($0.map(JSONValue.string)) })
        }
        if !reminders.isEmpty {
            body["reminders"] = .object(reminders.mapValues { $0.map(Self.reminder) ?? .null })
        }
        return .object(body)
    }

    func json() -> Data {
        body.data
    }

    private static func reminder(_ input: ReminderInput) -> JSONValue {
        var object: [String: JSONValue] = [
            "cadence": .string(input.cadence.rawValue), "interval": JSONValue(input.interval), "time": .string(input.time),
            "name": input.name.map(JSONValue.string) ?? .null,
        ]
        if let timezone = input.timezone {
            object["timezone"] = .string(timezone)
        }
        return .object(object)
    }

    // MARK: Building

    /// Adds a changed field, with its label, unknown year, new choices and reminder.
    mutating func add(_ editable: EditableField, locale: Locale) {
        let id = editable.id
        let offer = editable.field.offer
        switch editable.value {
        case let .labelled(_, label):
            fields[id] = Self.sent(editable.value, locale: locale)
            addLabel(label, id: id, offer: offer)
        case let .choices(set):
            fields[id] = Self.sent(editable.value, locale: locale)
            newChoices[id] = set.new.isEmpty ? nil : set.new
        case let .address(address):
            fields[id] = Self.sent(editable.value, locale: locale)
            if offer?.items.isEmpty == false {
                addLabel(address.label, id: id, offer: offer)
            }
        case let .date(date):
            guard case let .date(stored) = editable.baseline else { return }
            addDate(date, stored: stored, id: id, offer: offer, locale: locale)
        case let .file(file):
            if let picked = file.picked {
                files[id] = picked
            } else if file.removed {
                removedFiles.insert(id)
            }
        default:
            fields[id] = Self.sent(editable.value, locale: locale)
        }
    }

    /// The day and its unknown year when either changed, and the reminder when it changed: on, it
    /// is sent whole; off, it is taken away only when the contact held one.
    private mutating func addDate(_ date: DateDraft, stored: DateDraft, id: String, offer: FieldOffer?, locale: Locale) {
        if date.day != stored.day || date.yearUnknown != stored.yearUnknown {
            fields[id] = Self.sent(.date(date), locale: locale)
            if offer?.yearMayBeUnknown == true {
                yearIsUnknown[id] = date.yearUnknown
            }
        }
        guard let reminder = date.reminder, reminder != stored.reminder else { return }
        if reminder.isOn {
            reminders[id] = .some(reminder.input)
        } else if stored.reminder?.isOn == true {
            reminders[id] = .some(nil)
        }
    }

    private mutating func addLabel(_ label: LabelChoice, id: String, offer: FieldOffer?) {
        labels[id] = .some(label.labelID)
        let takesWording = offer?.items.first { $0.id == label.labelID }?.takesWording == true
        let wording = label.wording.trimmingCharacters(in: .whitespacesAndNewlines)
        labelWordings[id] = .some(takesWording && !wording.isEmpty ? wording : nil)
    }

    /// A value as `fields` takes it; an empty value is null, which empties the field.
    static func sent(_ value: FieldValue, locale: Locale) -> JSONValue { // swiftlint:disable:this cyclomatic_complexity
        guard !value.isEmpty || value.isRows else { return .null }
        switch value {
        case let .text(text), let .labelled(text, _):
            return .string(text)
        case let .number(text):
            return NumberText.parse(text, locale: locale).map(JSONValue.number) ?? .string(text)
        case let .duration(hours, minutes):
            return SectionDraft.minutes(hours: hours, minutes: minutes).map(JSONValue.init) ?? .null
        case let .yesNo(answer):
            return answer.map(JSONValue.bool) ?? .null
        case let .choice(id):
            return id.map(JSONValue.init) ?? .null
        case let .choices(set):
            return .array(set.ids.map(JSONValue.init))
        case let .address(address):
            return address.object
        case let .date(date):
            return date.day.map { .string($0.text) } ?? .null
        case let .relation(record):
            return record.map { .string($0.id) } ?? .null
        case .file:
            return .null
        case let .rows(rows):
            return .array(rows.map { row(of: $0, locale: locale) })
        }
    }

    /// A row as the save takes it: its id (none for a new row), and every sub-field's value, label
    /// and unknown year, so the row is kept whole.
    private static func row(of row: RowDraft, locale: Locale) -> JSONValue {
        var values: [String: JSONValue] = [:]
        var labels: [String: JSONValue] = [:]
        var wordings: [String: JSONValue] = [:]
        var unknownYear: [String: JSONValue] = [:]
        for child in row.items.compactMap(\.editable) {
            values[child.id] = sent(child.value, locale: locale)
            if let label = child.value.label, child.field.offer?.items.isEmpty == false {
                labels[child.id] = label.labelID.map(JSONValue.init) ?? .null
                let takesWording = child.field.offer?.items.first { $0.id == label.labelID }?.takesWording == true
                let wording = label.wording.trimmingCharacters(in: .whitespacesAndNewlines)
                wordings[child.id] = takesWording && !wording.isEmpty ? .string(wording) : .null
            }
            if case let .date(date) = child.value, date.yearUnknown {
                unknownYear[child.id] = .bool(true)
            }
        }
        var object: [String: JSONValue] = ["values": .object(values)]
        if let id = row.rowID {
            object["id"] = Int(id).map(JSONValue.init) ?? .string(id)
        }
        if !labels.isEmpty {
            object["labels"] = .object(labels)
            object["label_wordings"] = .object(wordings)
        }
        if !unknownYear.isEmpty {
            object["unknown_year"] = .object(unknownYear)
        }
        return .object(object)
    }
}

extension FieldValue {
    fileprivate var isRows: Bool {
        if case .rows = self {
            true
        } else {
            false
        }
    }

    /// The label picked beside an email, a phone or an address.
    var label: LabelChoice? {
        switch self {
        case let .labelled(_, label): label
        case let .address(address): address.label
        default: nil
        }
    }
}
