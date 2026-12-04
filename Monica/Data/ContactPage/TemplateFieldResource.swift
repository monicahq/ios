import Foundation

/// One field of a section, as the pages answer writes it. The keys added by monicahq/monica#8129
/// are optional, so an older instance still reads (`specs/010-contact-page-fields/contracts/monica-api.md`).
struct TemplateFieldResource: Decodable, Sendable {
    struct Input: Decodable, Sendable {
        let value: FlexibleText?
    }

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
    let input: Input?
    let choices: [String]?
    let addressLines: [String]?
    let reminder: String?
    let record: FieldRecordResource?
    let file: FieldFileResource?
    let rows: [Row]?
    let valueLabel: String?
    let unlabelledValue: String?

    enum CodingKeys: String, CodingKey {
        case id, label, type, value, input, choices, reminder, record, file, rows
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
