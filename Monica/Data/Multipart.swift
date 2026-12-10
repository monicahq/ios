// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// One part of a `multipart/form-data` body: a text, or a file.
struct MultipartPart: Hashable, Sendable {
    enum Content: Hashable, Sendable {
        case text(String)
        case file(name: String, contentType: String, data: Data)
    }

    let name: String
    let content: Content

    static func text(_ name: String, _ value: String) -> MultipartPart {
        MultipartPart(name: name, content: .text(value))
    }
}

/// A `multipart/form-data` body, the only way the API takes a file. See
/// `specs/016-contact-section-edit/research.md`, R8.
struct MultipartBody: Sendable {
    let parts: [MultipartPart]
    let boundary: String

    init(parts: [MultipartPart], boundary: String = "monica-\(UUID().uuidString)") {
        self.parts = parts
        self.boundary = boundary
    }

    var contentType: String {
        "multipart/form-data; boundary=\(boundary)"
    }

    var data: Data {
        var data = Data()
        for part in parts {
            data.append(Data("--\(boundary)\r\n".utf8))
            switch part.content {
            case let .text(value):
                data.append(Data("Content-Disposition: form-data; name=\"\(Self.escaped(part.name))\"\r\n\r\n".utf8))
                data.append(Data(value.utf8))
            case let .file(name, contentType, bytes):
                data.append(Data(
                    "Content-Disposition: form-data; name=\"\(Self.escaped(part.name))\"; filename=\"\(Self.escaped(name))\"\r\n".utf8
                ))
                data.append(Data("Content-Type: \(contentType)\r\n\r\n".utf8))
                data.append(bytes)
            }
            data.append(Data("\r\n".utf8))
        }
        data.append(Data("--\(boundary)--\r\n".utf8))
        return data
    }

    /// A name or file name inside the quotes of a header.
    private static func escaped(_ text: String) -> String {
        text.replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "").replacingOccurrences(of: "\"", with: "%22")
    }
}

extension SectionChanges {
    /// The body as form parts for a multipart `POST` with `_method=PUT`: keys in brackets
    /// (`fields[150][0][values][151]`), ids picked as `fields[130][]`, booleans as `1`/`0`, null as an
    /// empty string, each file under its field, and an empty part for a file removed. See
    /// `contracts/monica-api.md`, §2.
    func formParts() -> [MultipartPart] {
        var parts = [MultipartPart.text("_method", "PUT")]
        if case let .object(body) = body {
            for key in body.keys.sorted() {
                if let value = body[key] {
                    Self.flatten(value, key: key, into: &parts)
                }
            }
        }
        for id in files.keys.sorted() {
            if let file = files[id] {
                parts.append(MultipartPart(
                    name: "fields[\(id)]",
                    content: .file(name: file.name, contentType: file.mimeType, data: file.data)
                ))
            }
        }
        for id in removedFiles.sorted() {
            parts.append(.text("fields[\(id)]", ""))
        }
        return parts
    }

    private static func flatten(_ value: JSONValue, key: String, into parts: inout [MultipartPart]) {
        switch value {
        case let .object(object):
            for name in object.keys.sorted() {
                if let child = object[name] {
                    flatten(child, key: "\(key)[\(name)]", into: &parts)
                }
            }
        case let .array(values) where values.isEmpty:
            parts.append(.text(key, ""))
        case let .array(values):
            for (index, child) in values.enumerated() {
                if case .object = child {
                    flatten(child, key: "\(key)[\(index)]", into: &parts)
                } else {
                    flatten(child, key: "\(key)[]", into: &parts)
                }
            }
        case let .bool(bool):
            parts.append(.text(key, bool ? "1" : "0"))
        case .null:
            parts.append(.text(key, ""))
        case .string, .number:
            parts.append(.text(key, value.text ?? ""))
        }
    }
}
