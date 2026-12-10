// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// How a section's elements and a repeating field's rows are laid out.
struct SectionBlocksTests {
    private func field(_ id: String, _ type: String = "text", value: String? = "v", label: String? = nil) -> TemplateField {
        var field = TemplateField(
            id: id, label: label ?? id, type: type, isHidden: false, value: value, rawValue: nil, file: nil, rows: nil
        )
        if TemplateField.layoutTypes.contains(type) {
            field.storesValue = false
        }
        return field
    }

    private func help(_ id: String, _ text: String) -> TemplateField {
        var help = field(id, "help", value: nil, label: "")
        help.helpText = text
        return help
    }

    private func section(_ fields: [TemplateField], title: String = "Identity") -> TemplateSection {
        TemplateSection(id: "s", title: title, fields: fields)
    }

    // MARK: Story 5: blocks

    @Test func `fields make one card under the section's title`() {
        let nickname = field("nickname")
        let gender = field("gender")

        #expect(section([nickname, gender]).blocks == [.card(id: "s-title", title: "Identity", fields: [nickname, gender])])
    }

    @Test func `a heading opens a new titled card`() {
        let nickname = field("nickname")
        let phone = field("phone")

        let blocks = section([nickname, field("h", "heading", value: nil, label: "Ways to connect"), phone]).blocks

        #expect(blocks == [
            .card(id: "s-title", title: "Identity", fields: [nickname]),
            .card(id: "h", title: "Ways to connect", fields: [phone]),
        ])
    }

    @Test func `a help after the fields shows under their card, a divider between blocks`() {
        let phone = field("phone")
        let after = field("after")

        let blocks = section([phone, help("help", "Tap a number to call."), field("d", "divider", value: nil), after]).blocks

        #expect(blocks == [
            .card(id: "s-title", title: "Identity", fields: [phone]),
            .help(id: "help", text: "Tap a number to call."),
            .divider(id: "d"),
            .card(id: "after", title: nil, fields: [after]),
        ])
    }

    @Test func `a help first shows under the title, above the card`() {
        let phone = field("phone")

        let blocks = section([help("help", "Read me."), phone]).blocks

        #expect(blocks == [
            .card(id: "s-title", title: "Identity", fields: []),
            .help(id: "help", text: "Read me."),
            .card(id: "phone", title: nil, fields: [phone]),
        ])
    }

    @Test func `a help without words uses its label, and with none is left out`() {
        var labelled = field("h1", "help", value: nil, label: "Ask first.")
        labelled.storesValue = false

        #expect(section([labelled], title: "").blocks == [.help(id: "h1", text: "Ask first.")])
        #expect(section([field("h2", "help", value: nil, label: "")], title: "").blocks == [])
    }

    @Test func `a section with no element gives no block, an untitled empty card is dropped`() {
        #expect(section([]).blocks == [])
        #expect(section([field("d", "divider", value: nil)], title: "").blocks == [.divider(id: "d")])
    }

    // MARK: Story 6: images share a row

    @Test func `image fields that follow each other share a row of three`() {
        func image(_ id: String) -> TemplateField {
            TemplateField(
                id: id, label: id, type: "image", isHidden: false, value: nil, rawValue: nil,
                file: TemplateFile(id: id, name: "\(id).png", mimeType: nil, size: nil, content: nil), rows: nil
            )
        }
        let text = field("text")

        let items = CardItem.items(of: [image("a"), image("b"), image("c"), image("d"), text, image("e")])

        #expect(items == [
            .images([image("a"), image("b"), image("c")]),
            .images([image("d")]),
            .field(text),
            .images([image("e")]),
        ])
    }

    // MARK: Story 4: rows

    @Test func `a row is titled by its first filled value, the others under it`() {
        let vaccine = field("vaccine", value: "Flu")
        let date = field("date", "date", value: "12/10/2026")
        let row = FieldRow(id: "1", fields: [field("empty", value: nil), vaccine, date, field("d", "divider", value: nil)])

        #expect(row.title == "Flu")
        #expect(row.otherFields == [field("empty", value: nil), date])
    }

    @Test func `a row with nothing filled has no title and lists every field`() {
        let row = FieldRow(id: "1", fields: [field("a", value: nil), field("b", value: nil)])

        #expect(row.title == nil)
        #expect(row.otherFields.count == 2)
    }

    @Test func `a hidden value never titles a row`() {
        let hidden = TemplateField(id: "h", label: "h", type: "text", isHidden: true, value: nil, rawValue: nil, file: nil, rows: nil)
        let row = FieldRow(id: "1", fields: [hidden, field("b", value: "Dose 1")])

        #expect(row.title == "Dose 1")
        #expect(row.otherFields == [hidden])
    }
}
