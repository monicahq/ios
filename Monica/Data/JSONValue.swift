// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// A JSON value of any shape. A field's `input.value` changes shape with the field's type (text,
/// number, yes or no, ids, an address object), and the section save takes it back the same way. See
/// `specs/016-contact-section-edit/data-model.md`, `FieldInput`.
enum JSONValue: Hashable, Codable, Sendable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case array([JSONValue])
    case object([String: JSONValue])
    case null

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let bool = try? container.decode(Bool.self) {
            self = .bool(bool)
        } else if let number = try? container.decode(Double.self) {
            self = .number(number)
        } else if let string = try? container.decode(String.self) {
            self = .string(string)
        } else if let array = try? container.decode([JSONValue].self) {
            self = .array(array)
        } else {
            self = try .object(container.decode([String: JSONValue].self))
        }
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case let .string(string): try container.encode(string)
        case let .number(number): try container.encode(number)
        case let .bool(bool): try container.encode(bool)
        case let .array(array): try container.encode(array)
        case let .object(object): try container.encode(object)
        case .null: try container.encodeNil()
        }
    }

    /// An id, as the API writes the ids of choices and labels.
    init(_ id: Int) {
        self = .number(Double(id))
    }

    /// The value written as text: a string as it is, a whole number without decimals.
    var text: String? {
        switch self {
        case let .string(string): string
        case let .number(number):
            if number.rounded() == number, abs(number) < 1e15 {
                String(Int(number))
            } else {
                String(number)
            }
        default: nil
        }
    }

    var number: Double? {
        switch self {
        case let .number(number): number
        case let .string(string): Double(string)
        default: nil
        }
    }

    var bool: Bool? {
        if case let .bool(bool) = self {
            bool
        } else {
            nil
        }
    }

    /// Whole numbers, as a multiple choice gives the ids picked.
    var ints: [Int]? {
        guard case let .array(values) = self else { return nil }
        return values.compactMap { $0.number.map { Int($0) } }
    }

    var object: [String: JSONValue]? {
        if case let .object(object) = self {
            object
        } else {
            nil
        }
    }

    /// The JSON text, keys sorted.
    var data: Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(self)) ?? Data("null".utf8)
    }
}
