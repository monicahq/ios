// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// The photo of the people a relationship names: only its presence is read. See
/// `specs/024-relationship-photos/spec.md`.
struct RelatedPhotoDecodingTests {
    private func decode<Value: Decodable>(_ type: Value.Type, _ json: String) throws -> Value {
        try JSONDecoder().decode(type, from: Data(json.utf8))
    }

    private func relationships() throws -> ContactRelationships {
        let items = FakeMonica.chandler.relationships.joined(separator: ",")
        let types = FakeMonica.relationshipTypes.joined(separator: ",")
        let links = try decode(ApiPage<RelationshipResource>.self, #"{"data":[\#(items)],"meta":{"page":1,"total":1}}"#)
        let kinds = try decode(ApiPage<RelationshipTypeResource>.self, #"{"data":[\#(types)],"meta":{"page":1,"total":1}}"#)
        return contactRelationships(contactID: "chandlerbing", relationships: links.items, types: kinds.items)
    }

    @Test func `a related person has a photo only when the instance says so, and never a partial one`() throws {
        let links = try relationships().relationships

        // Monica Geller has one; Helena and Nora (partial) come without the field: no photo.
        #expect(links.first { $0.other.id == "monicageller" }?.other.hasPhoto == true)
        #expect(links.first { $0.other.id == "helenabing" }?.other.hasPhoto == false)
        #expect(links.first { $0.other.id == "norabing" }?.other.hasPhoto == false)
    }

    @Test func `a person of a relationship answered with or without the photo fields`() throws {
        let plain = try decode(RelationshipSide.self, #"{"id":"p","name":"Pam","is_partial":false,"role":"partner"}"#)
        let photo = #"{"id":"p","name":"Pam","is_partial":true,"role":"partner","avatar":{"id":"f","url":"u"}}"#
        let withPhoto = try decode(RelationshipSide.self, photo)

        #expect(plain.avatar == nil)
        #expect(withPhoto.avatar != nil)
    }

    @Test func `a copy written before the photo was kept reads back without one`() throws {
        let old = try decode(Related.self, #"{"id":"p","name":"Pam","isPartial":false,"role":"partner"}"#)
        let person = Related(id: "p", name: "Pam", isPartial: false, role: nil, hasPhoto: true)
        let kept = try JSONDecoder().decode(Related.self, from: JSONEncoder().encode(person))

        #expect(old == Related(id: "p", name: "Pam", isPartial: false, role: "partner"))
        #expect(kept.hasPhoto)
    }
}
