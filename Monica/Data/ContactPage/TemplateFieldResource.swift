// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// One field of a section, as the pages answer writes it. The keys added by monicahq/monica#8129
/// are optional, so an older instance still reads (`specs/010-contact-page-fields/contracts/monica-api.md`).
struct TemplateFieldResource: Decodable, Sendable {
    struct Row: Decodable, Sendable {
        let id: FlexibleText
        let fields: [TemplateFieldResource]?
    }

    let id: FlexibleText
    let label: String?
    let type: String?
    let isHidden: Bool?
    let storesValue: Bool?
    let helpText: String?
    let value: String?
    let input: FieldInputResource?
    let choices: [String]?
    let addressLines: [String]?
    let reminder: String?
    let record: FieldRecordResource?
    let file: FieldFileResource?
    let rows: [Row]?
    let valueLabel: String?
    let unlabelledValue: String?
    let isRequired: Bool?
    let offer: FieldOfferResource?
    let reminderInput: ReminderInputResource?

    enum CodingKeys: String, CodingKey {
        case id, label, type, value, input, choices, reminder, record, file, rows, offer
        case isRequired = "is_required"
        case reminderInput = "reminder_input"
        case isHidden = "is_hidden"
        case storesValue = "stores_value"
        case helpText = "help_text"
        case addressLines = "address_lines"
        case valueLabel = "value_label"
        case unlabelledValue = "unlabelled_value"
    }

    /// The types whose raw value is kept, for dialling, writing or opening (009 research.md R5).
    static let typesWithRawValue: Set<String> = ["phone", "email", "url"]

    var field: TemplateField {
        let type = type ?? "text"
        let hidden = isHidden ?? false
        var field = TemplateField(
            id: id.text,
            label: label ?? "",
            type: type,
            isHidden: hidden,
            value: hidden ? nil : value,
            rawValue: hidden || !Self.typesWithRawValue.contains(type) ? nil : input?.value?.text,
            file: hidden ? nil : file?.file,
            rows: hidden ? nil : rows.map { $0.map { FieldRow(id: $0.id.text, fields: ($0.fields ?? []).map(\.field)) } },
            storesValue: storesValue,
            helpText: helpText
        )
        // A field hidden from the session keeps its label only.
        guard !hidden else { return field }
        field.choices = choices
        field.addressLines = addressLines
        field.reminder = reminder
        field.record = record?.record
        field.valueLabel = valueLabel
        field.unlabelledValue = unlabelledValue
        field.isRequired = isRequired
        field.input = input?.input
        field.offer = offer?.offer
        field.reminderInput = reminderInput?.reminderInput
        return field
    }
}

extension FieldFileResource {
    /// Nil without an id or a name: nothing to show nor ask.
    var file: TemplateFile? {
        guard let id = id?.text, let name, !name.isEmpty else { return nil }
        return TemplateFile(id: id, name: name, mimeType: mimeType, size: size, content: content.flatMap(URL.init(string:)))
    }
}

extension FieldRecordResource {
    /// Nil without an id or a name: the relation points to nothing the app can show.
    var record: RelatedRecord? {
        guard let id = id?.text, let name, !name.isEmpty else { return nil }
        return RelatedRecord(
            kind: RelatedRecord.Kind(type ?? ""),
            id: id,
            name: name,
            initials: initials,
            colour: avatarColour,
            isPartial: isPartial ?? false,
            entityType: entityType
        )
    }
}

/// A field's stored value, as the pages answer writes it since monicahq/monica#8160.
struct FieldInputResource: Decodable, Sendable {
    let value: JSONValue?
    let labelID: Int?
    let labelWording: String?
    let yearIsUnknown: Bool?
    let monthIsUnknown: Bool?

    enum CodingKeys: String, CodingKey {
        case value
        case labelID = "label_id"
        case labelWording = "label_wording"
        case yearIsUnknown = "year_is_unknown"
        case monthIsUnknown = "month_is_unknown"
    }

    var input: FieldInput {
        FieldInput(
            value: value == .null ? nil : value, labelID: labelID, labelWording: labelWording,
            yearIsUnknown: yearIsUnknown ?? false, monthIsUnknown: monthIsUnknown ?? false
        )
    }
}

/// What a field accepts, as the pages answer writes it since monicahq/monica#8160.
struct FieldOfferResource: Decodable, Sendable {
    let items: [OfferedItemResource]?
    let takesNewChoices: Bool?
    let min: Double?
    let max: Double?
    let acceptedMimeTypes: [String]?
    let maxFileSize: Int?
    let uploadsAvailable: Bool?
    let relation: RelationOfferResource?
    let rowsMin: Int?
    let rowsMax: Int?
    let fields: [TemplateFieldResource]?
    let takesReminder: Bool?
    let yearMayBeUnknown: Bool?

    enum CodingKeys: String, CodingKey {
        case items, min, max, relation, fields
        case takesNewChoices = "takes_new_choices"
        case acceptedMimeTypes = "accepted_mime_types"
        case maxFileSize = "max_file_size"
        case uploadsAvailable = "uploads_available"
        case rowsMin = "rows_min"
        case rowsMax = "rows_max"
        case takesReminder = "takes_reminder"
        case yearMayBeUnknown = "year_may_be_unknown"
    }

    var offer: FieldOffer {
        FieldOffer(
            items: (items ?? []).compactMap { item in
                Int(item.id.text).map {
                    OfferedItem(id: $0, label: item.label ?? "", isActive: item.isActive ?? true, takesWording: item.takesWording ?? false)
                }
            },
            takesNewChoices: takesNewChoices ?? false,
            min: min,
            max: max,
            acceptedMimeTypes: acceptedMimeTypes ?? [],
            maxFileSize: maxFileSize,
            uploadsAvailable: uploadsAvailable,
            relation: relation.flatMap { relation in
                switch relation.target {
                case "contact": .contact
                case "entity": .entity(typeID: relation.entityType?.id?.text, typeName: relation.entityType?.name)
                default: nil
                }
            },
            rowsMin: rowsMin,
            rowsMax: rowsMax,
            rowFields: fields?.map(\.field),
            takesReminder: takesReminder ?? false,
            yearMayBeUnknown: yearMayBeUnknown ?? false
        )
    }
}

/// A date's active reminder, as the pages answer writes it since monicahq/monica#8160.
struct ReminderInputResource: Decodable, Sendable {
    let cadence: String?
    let interval: Int?
    let time: String?
    let timezone: String?
    let name: String?

    var reminderInput: ReminderInput {
        ReminderInput(
            cadence: cadence.flatMap(ReminderRepeat.Cadence.init(rawValue:)) ?? .yearly,
            interval: interval ?? 1,
            time: time ?? "09:00",
            timezone: timezone,
            name: name
        )
    }
}

/// A file of a field, as the pages answer writes it.
struct FieldFileResource: Decodable, Sendable {
    let id: FlexibleText?
    let name: String?
    let mimeType: String?
    let size: Int?
    let content: String?

    enum CodingKeys: String, CodingKey {
        case id, name, size, content
        case mimeType = "mime_type"
    }
}

/// What a relation field points to, as the pages answer writes it.
struct FieldRecordResource: Decodable, Sendable {
    let type: String?
    let id: FlexibleText?
    let name: String?
    let initials: String?
    let avatarColour: String?
    let isPartial: Bool?
    let entityType: String?

    enum CodingKeys: String, CodingKey {
        case type, id, name, initials
        case avatarColour = "avatar_colour"
        case isPartial = "is_partial"
        case entityType = "entity_type"
    }
}

/// One item a field offers.
struct OfferedItemResource: Decodable, Sendable {
    let id: FlexibleText
    let label: String?
    let isActive: Bool?
    let takesWording: Bool?

    enum CodingKeys: String, CodingKey {
        case id, label
        case isActive = "is_active"
        case takesWording = "takes_wording"
    }
}

/// What a relation field may point to.
struct RelationOfferResource: Decodable, Sendable {
    struct EntityType: Decodable, Sendable {
        let id: FlexibleText?
        let name: String?
    }

    let target: String?
    let entityType: EntityType?

    enum CodingKeys: String, CodingKey {
        case target
        case entityType = "entity_type"
    }
}
