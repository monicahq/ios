// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

// What a field of a contact's page says about editing it, since monicahq/monica#8160. See
// `specs/016-contact-section-edit/data-model.md`.

/// A field's value as the section save takes it back.
struct FieldInput: Hashable, Codable, Sendable {
    var value: JSONValue?
    var labelID: Int?
    var labelWording: String?
    var yearIsUnknown = false
    /// Never offered (the web does not), sent back unchanged.
    var monthIsUnknown = false
}

/// What a field accepts, so its control can be built without the template.
struct FieldOffer: Hashable, Codable, Sendable {
    /// The choices of a select, radio or multiselect; the labels of an email, phone or address.
    var items: [OfferedItem] = []
    var takesNewChoices = false
    var min: Double?
    var max: Double?
    /// Empty means any kind.
    var acceptedMimeTypes: [String] = []
    /// In bytes.
    var maxFileSize: Int?
    var uploadsAvailable: Bool?
    var relation: RelationTarget?
    var rowsMin: Int?
    var rowsMax: Int?
    /// For a repeater: the fields of a new row, every value empty.
    var rowFields: [TemplateField]?
    /// A date at the top of a section, which takes a reminder.
    var takesReminder = false
    /// A recurring date, whose year may be unknown.
    var yearMayBeUnknown = false
}

/// One choice or label a field offers.
struct OfferedItem: Hashable, Codable, Sendable, Identifiable {
    let id: Int
    let label: String
    /// False for a choice switched off that the contact still holds.
    var isActive = true
    /// The label that takes a wording typed beside it.
    var takesWording = false
}

/// What a relation field may point to.
enum RelationTarget: Hashable, Codable, Sendable {
    case contact
    /// A record of one kind, or of any kind when the type is nil.
    case entity(typeID: String?, typeName: String?)
}

/// A date's reminder, in the shape the section save takes.
struct ReminderInput: Hashable, Codable, Sendable {
    var cadence: ReminderRepeat.Cadence
    var interval: Int
    /// HH:MM.
    var time: String
    var timezone: String?
    /// Nil while the reminder carries the name it gets by default.
    var name: String?
}

extension TemplateSection {
    /// Whether the section has a field the person can change here, which earns it a pencil.
    var isEditable: Bool {
        fields.contains { field in
            if case .field = DraftItem.make(field, inRow: false) {
                true
            } else {
                false
            }
        }
    }
}
