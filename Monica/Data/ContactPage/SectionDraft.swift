// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// The section being edited, field by field, in the template's order. See
/// `specs/016-contact-section-edit/data-model.md`, "SectionDraft".
struct SectionDraft: Hashable, Sendable {
    let sectionID: String
    let title: String
    private(set) var items: [DraftItem]
    let locale: Locale
    /// How many rows were added, to give each new row an identity of its own.
    private var addedRows = 0

    init(section: TemplateSection, locale: Locale = .current) {
        sectionID = section.id
        title = section.title
        self.locale = locale
        items = section.fields.map { DraftItem.make($0, inRow: false, locale: locale) }
    }

    var hasChanges: Bool {
        items.contains { $0.editable?.isChanged == true }
    }

    /// Every field the person can change, rows' sub-fields included, in the template's order.
    var paths: [FieldPath] {
        items.flatMap { item -> [FieldPath] in
            guard let editable = item.editable else { return [] }
            var paths = [FieldPath(fieldID: editable.id)]
            if case let .rows(rows) = editable.value {
                for (index, row) in rows.enumerated() {
                    paths += row.items.compactMap(\.editable).map { FieldPath(fieldID: editable.id, row: index, childID: $0.id) }
                }
            }
            return paths
        }
    }

    func editable(at path: FieldPath) -> EditableField? {
        guard let editable = items.lazy.compactMap(\.editable).first(where: { $0.id == path.fieldID }) else { return nil }
        guard let row = path.row, let childID = path.childID else { return editable }
        guard case let .rows(rows) = editable.value, rows.indices.contains(row) else { return nil }
        return rows[row].items.lazy.compactMap(\.editable).first { $0.id == childID }
    }

    /// Changes the value at `path`; nothing happens for a path naming no field that can change.
    mutating func set(_ value: FieldValue, at path: FieldPath) {
        guard let index = items.firstIndex(where: { $0.editable?.id == path.fieldID }), var editable = items[index].editable else { return }
        if let row = path.row, let childID = path.childID {
            guard case var .rows(rows) = editable.value, rows.indices.contains(row),
                  let childIndex = rows[row].items.firstIndex(where: { $0.editable?.id == childID }),
                  var child = rows[row].items[childIndex].editable
            else { return }
            child.value = value
            rows[row].items[childIndex] = .field(child)
            editable.value = .rows(rows)
        } else {
            editable.value = value
        }
        items[index] = .field(editable)
    }

    /// Adds an empty row at the end of a repeater, made of the fields its offer gives.
    mutating func addRow(to fieldID: String) {
        guard let editable = editable(at: FieldPath(fieldID: fieldID)), case let .rows(rows) = editable.value,
              let rowFields = editable.field.offer?.rowFields
        else { return }
        if let max = editable.field.offer?.rowsMax, rows.count >= max {
            return
        }
        addedRows += 1
        let row = RowDraft(id: "new-\(addedRows)", rowID: nil, items: rowFields.map { DraftItem.make($0, inRow: true, locale: locale) })
        set(.rows(rows + [row]), at: FieldPath(fieldID: fieldID))
    }

    mutating func removeRow(_ index: Int, from fieldID: String) {
        guard let editable = editable(at: FieldPath(fieldID: fieldID)), case var .rows(rows) = editable.value,
              rows.indices.contains(index)
        else { return }
        rows.remove(at: index)
        set(.rows(rows), at: FieldPath(fieldID: fieldID))
    }

    // MARK: Sending

    /// Only the fields whose value changed, in the shape the section save takes (research.md R5).
    func changes() -> SectionChanges {
        var changes = SectionChanges()
        for editable in items.compactMap(\.editable) where editable.isChanged {
            changes.add(editable, locale: locale)
        }
        return changes
    }

    // MARK: Checking

    /// What can be known wrong before sending, for the fields that changed (research.md R6).
    func check() -> [FieldPath: FieldProblem] {
        var problems: [FieldPath: FieldProblem] = [:]
        for editable in items.compactMap(\.editable) where editable.isChanged {
            let path = FieldPath(fieldID: editable.id)
            if let problem = Self.problem(of: editable, locale: locale) {
                problems[path] = problem
            }
            if case let .rows(rows) = editable.value {
                for (index, row) in rows.enumerated() {
                    for child in row.items.compactMap(\.editable) {
                        if let problem = Self.problem(of: child, locale: locale) {
                            problems[FieldPath(fieldID: editable.id, row: index, childID: child.id)] = problem
                        }
                    }
                }
            }
        }
        return problems
    }

    // swiftlint:disable:next cyclomatic_complexity
    private static func problem(of editable: EditableField, locale: Locale) -> FieldProblem? {
        let field = editable.field
        let offer = field.offer
        if field.isRequired == true, editable.value.isEmpty {
            return .required
        }
        switch editable.value {
        case let .number(text) where !text.trimmingCharacters(in: .whitespaces).isEmpty:
            guard let number = NumberText.parse(text, locale: locale) else { return .notANumber }
            if let min = offer?.min, number < min {
                return .outOfRange(min: min, max: offer?.max)
            }
            if let max = offer?.max, number > max {
                return .outOfRange(min: offer?.min, max: max)
            }
        case let .duration(hours, minutes) where !(hours + minutes).trimmingCharacters(in: .whitespaces).isEmpty:
            guard let total = Self.minutes(hours: hours, minutes: minutes) else { return .notANumber }
            if total < 1 {
                return .durationTooShort
            }
        case let .date(date):
            if date.reminder?.isOn == true, date.day == nil {
                return .reminderNeedsADate
            }
        case let .file(file):
            guard let picked = file.picked else { break }
            if let max = offer?.maxFileSize, picked.data.count > max {
                return .fileTooLarge(max: max)
            }
            if !Self.accepts(offer?.acceptedMimeTypes ?? [], picked.mimeType) {
                return .fileKindRefused
            }
        case let .rows(rows):
            if let max = offer?.rowsMax, rows.count > max {
                return .tooManyRows(max: max)
            }
            if let min = offer?.rowsMin, rows.count < min {
                return .tooFewRows(min: min)
            }
        default:
            break
        }
        return nil
    }

    /// Hours and minutes typed, in minutes; nil when either is not a whole number.
    static func minutes(hours: String, minutes: String) -> Int? {
        let hours = hours.trimmingCharacters(in: .whitespaces)
        let minutes = minutes.trimmingCharacters(in: .whitespaces)
        guard let hourCount = hours.isEmpty ? 0 : Int(hours), let minuteCount = minutes.isEmpty ? 0 : Int(minutes),
              hourCount >= 0, minuteCount >= 0
        else { return nil }
        return hourCount * 60 + minuteCount
    }

    /// Whether a file of `mimeType` is one of the kinds accepted; `image/*` takes every image.
    static func accepts(_ accepted: [String], _ mimeType: String) -> Bool {
        guard !accepted.isEmpty else { return true }
        let type = mimeType.lowercased()
        return accepted.contains { pattern in
            let pattern = pattern.lowercased()
            return pattern.hasSuffix("/*") ? type.hasPrefix(String(pattern.dropLast())) : pattern == type
        }
    }
}

/// What can be wrong with a field, said by the screen in words.
enum FieldProblem: Hashable, Sendable {
    case required
    case notANumber
    case outOfRange(min: Double?, max: Double?)
    case durationTooShort
    case fileTooLarge(max: Int)
    case fileKindRefused
    /// The file picked could not be read on the phone.
    case fileUnreadable
    case tooManyRows(max: Int)
    case tooFewRows(min: Int)
    case reminderNeedsADate
    /// The instance's own words.
    case instance(String)
}

extension FieldValue {
    /// Holds nothing: what a required field may not be.
    var isEmpty: Bool {
        switch self {
        case let .text(text), let .labelled(text, _), let .number(text):
            text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case let .duration(hours, minutes): (hours + minutes).trimmingCharacters(in: .whitespaces).isEmpty
        case let .yesNo(answer): answer == nil
        case let .choice(id): id == nil
        case let .choices(set): set.ids.isEmpty && set.new.isEmpty
        case let .address(address): address.isEmpty
        case let .date(date): date.day == nil
        case let .relation(record): record == nil
        case let .file(file): file.isEmpty
        case let .rows(rows): rows.isEmpty
        }
    }
}
