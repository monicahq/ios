// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

// How a section's elements, a repeating field's rows and a page's images are laid out, decided
// without a view. See `specs/010-contact-page-fields/research.md`, R3, R6 and R8.

/// One block of a section, in the template's order.
enum SectionBlock: Hashable, Identifiable {
    /// A card of fields under an optional title (the section's, or a heading's).
    case card(id: String, title: String?, fields: [TemplateField])
    case help(id: String, text: String)
    case divider(id: String)

    var id: String {
        switch self {
        case let .card(id, _, _), let .help(id, _), let .divider(id): id
        }
    }
}

extension TemplateSection {
    /// The section as the page draws it: the first card titled with the section's title; a heading
    /// opens a new titled card; a divider and a help text end the card and take their own place. An
    /// untitled card with no field is left out; a section with no element gives no block.
    var blocks: [SectionBlock] {
        guard !fields.isEmpty else { return [] }
        var blocks: [SectionBlock] = []
        var title: String? = title.isEmpty ? nil : title
        var cardID = "\(id)-title"
        var cardFields: [TemplateField] = []

        func closeCard() {
            if title != nil || !cardFields.isEmpty {
                blocks.append(.card(id: cardID, title: title, fields: cardFields))
            }
            title = nil
            cardFields = []
        }

        for field in fields {
            guard field.isLayout else {
                if cardFields.isEmpty, title == nil {
                    cardID = field.id
                }
                cardFields.append(field)
                continue
            }
            closeCard()
            cardID = "\(field.id)-after"
            switch field.type {
            case "heading":
                title = field.label
                cardID = field.id
            case "divider":
                blocks.append(.divider(id: field.id))
            default:
                // A help text; any other element holding no value shows its words the same way.
                let text = [field.helpText, field.label].compactMap(\.self).first { !$0.isEmpty }
                if let text {
                    blocks.append(.help(id: field.id, text: text))
                }
            }
        }
        closeCard()
        return blocks
    }
}

extension FieldRow {
    /// The row's title: the text of its first filled sub-field shown as text, a link or choices.
    var title: String? {
        titleField.flatMap(Self.titleText)
    }

    /// The sub-fields under the title, layout elements left out.
    var otherFields: [TemplateField] {
        let titleID = titleField?.id
        return fields.filter { !$0.isLayout && $0.id != titleID }
    }

    private var titleField: TemplateField? {
        fields.first { Self.titleText(of: $0) != nil }
    }

    private static func titleText(of field: TemplateField) -> String? {
        switch field.display {
        case let .text(text, _), let .link(text, _, _): text
        case let .choices(choices): choices.joined(separator: ", ")
        default: nil
        }
    }
}

/// One line of a card: a field, or image fields following each other, which share a row.
enum CardItem: Hashable, Identifiable {
    case field(TemplateField)
    case images([TemplateField])

    var id: String {
        switch self {
        case let .field(field): field.id
        case let .images(fields): fields.first?.id ?? ""
        }
    }

    /// The fields in card order, image fields that follow each other grouped (three per row).
    static func items(of fields: [TemplateField]) -> [CardItem] {
        var items: [CardItem] = []
        for field in fields where !field.isLayout {
            guard case .image = field.display else {
                items.append(.field(field))
                continue
            }
            if case var .images(group) = items.last, group.count < 3 {
                group.append(field)
                items[items.count - 1] = .images(group)
            } else {
                items.append(.images([field]))
            }
        }
        return items
    }
}

/// An image of the page, as the full-screen view pages through them.
struct PageImage: Hashable, Identifiable {
    /// The field's id, with its row's for a field in a row.
    let id: String
    let caption: String
    let address: URL
}

extension TemplatePage {
    /// Every image of the page the session can open, in the page's order, rows included.
    var images: [PageImage] {
        var images: [PageImage] = []
        func walk(_ fields: [TemplateField], prefix: String) {
            for field in fields {
                switch field.display {
                case let .image(file):
                    if let address = file.content {
                        images.append(PageImage(id: prefix + field.id, caption: field.label, address: address))
                    }
                case let .rows(rows):
                    for row in rows {
                        walk(row.fields, prefix: "\(prefix)\(field.id)/\(row.id)/")
                    }
                default:
                    continue
                }
            }
        }
        walk(sections.flatMap(\.fields), prefix: "")
        return images
    }
}
