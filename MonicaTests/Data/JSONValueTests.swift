// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// A JSON value of any shape, as a field's `input.value` and the section save use it. See
/// `specs/016-contact-section-edit/data-model.md`, `FieldInput`.
struct JSONValueTests {
    private func decoded(_ json: String) throws -> JSONValue {
        try JSONDecoder().decode(JSONValue.self, from: Data(json.utf8))
    }

    @Test func `each shape decodes to its case`() throws {
        #expect(try decoded(#""Joey""#) == .string("Joey"))
        #expect(try decoded("178") == .number(178))
        #expect(try decoded("1.5") == .number(1.5))
        #expect(try decoded("true") == .bool(true))
        #expect(try decoded("null") == .null)
        #expect(try decoded("[6,9]") == .array([.number(6), .number(9)]))
        #expect(try decoded(#"{"city":"New York"}"#) == .object(["city": .string("New York")]))
    }

    @Test func `an address and ids come back as they were sent`() throws {
        let address = JSONValue.object(["street": .string("90 Bedford Street"), "country": .string("US"), "po_box": .null])

        #expect(try decoded(String(bytes: address.data, encoding: .utf8) ?? "") == address)
        #expect(String(bytes: JSONValue.array([JSONValue(6), JSONValue(9)]).data, encoding: .utf8) == "[6,9]")
    }

    @Test func `null is written as JSON null, keys sorted`() {
        let value = JSONValue.object(["b": .null, "a": .bool(false)])

        #expect(String(bytes: value.data, encoding: .utf8) == #"{"a":false,"b":null}"#)
    }

    @Test func `the accessors read what they can`() {
        #expect(JSONValue.number(90).text == "90")
        #expect(JSONValue.number(1.5).text == "1.5")
        #expect(JSONValue.string("12").number == 12)
        #expect(JSONValue.array([.number(6), .string("x")]).ints == [6])
        #expect(JSONValue.bool(true).bool == true)
        #expect(JSONValue.string("a").object == nil)
        #expect(JSONValue.null.text == nil)
    }
}
