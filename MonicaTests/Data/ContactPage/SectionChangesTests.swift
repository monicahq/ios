// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// How a section save is written, as JSON or as multipart form parts, and how the instance's
/// refusals name the fields. See `specs/016-contact-section-edit/contracts/monica-api.md`, §2.
struct SectionChangesTests {
    private func sample() -> SectionChanges {
        var changes = SectionChanges()
        changes.fields = [
            "118": .string("+1 555 0199"), "121": .string("1990-04-19"), "130": .array([.number(12), .number(31)]), "140": .null,
            "150": .array([
                .object(["id": .number(7), "values": .object(["151": .string("Flu")])]),
                .object(["values": .object(["151": .string("COVID-19")])]),
            ]),
        ]
        changes.labels = ["118": 32]
        changes.labelWordings = ["118": nil]
        changes.yearIsUnknown = ["121": true]
        changes.newChoices = ["130": ["Finer Things Club"]]
        changes.reminders = ["121": ReminderInput(cadence: .yearly, interval: 1, time: "08:30", name: nil)]
        return changes
    }

    @Test func `the JSON body holds every key that changed, nulls kept, empty keys left out`() {
        let json = String(bytes: sample().json(), encoding: .utf8)

        #expect(json == """
        {"fields":{"118":"+1 555 0199","121":"1990-04-19","130":[12,31],"140":null,\
        "150":[{"id":7,"values":{"151":"Flu"}},{"values":{"151":"COVID-19"}}]},\
        "label_wordings":{"118":null},"labels":{"118":32},"new_choices":{"130":["Finer Things Club"]},\
        "reminders":{"121":{"cadence":"yearly","interval":1,"name":null,"time":"08:30"}},"year_is_unknown":{"121":true}}
        """)
        #expect(String(bytes: SectionChanges().json(), encoding: .utf8) == "{}")
        #expect(SectionChanges().isEmpty)
        #expect(!sample().isEmpty)
    }

    @Test func `the form parts flatten the body in brackets, with the files at the end`() {
        var changes = sample()
        changes.files = ["160": PickedFile(name: "lease.pdf", mimeType: "application/pdf", data: Data("pdf".utf8))]
        changes.removedFiles = ["161"]
        changes.fields["170"] = .array([])
        changes.fields["171"] = .bool(false)

        let parts = changes.formParts()

        #expect(parts.map(\.name) == [
            "_method", "fields[118]", "fields[121]", "fields[130][]", "fields[130][]", "fields[140]",
            "fields[150][0][id]", "fields[150][0][values][151]", "fields[150][1][values][151]", "fields[170]", "fields[171]",
            "label_wordings[118]", "labels[118]", "new_choices[130][]", "reminders[121][cadence]", "reminders[121][interval]",
            "reminders[121][name]", "reminders[121][time]", "year_is_unknown[121]", "fields[160]", "fields[161]",
        ])
        let texts = Dictionary(parts.compactMap { part -> (String, String)? in
            if case let .text(value) = part.content {
                (part.name, value)
            } else {
                nil
            }
        }, uniquingKeysWith: { "\($0),\($1)" })
        #expect(texts["_method"] == "PUT")
        #expect(texts["fields[130][]"] == "12,31")
        #expect(texts["fields[140]"] == "")
        #expect(texts["fields[150][0][id]"] == "7")
        #expect(texts["fields[170]"] == "")
        #expect(texts["fields[171]"] == "0")
        #expect(texts["year_is_unknown[121]"] == "1")
        #expect(texts["fields[161]"] == "")
        #expect(parts.contains(MultipartPart(
            name: "fields[160]", content: .file(name: "lease.pdf", contentType: "application/pdf", data: Data("pdf".utf8))
        )))
    }

    @Test func `the multipart body writes each part between boundaries`() {
        let body = MultipartBody(parts: [
            .text("_method", "PUT"),
            MultipartPart(name: "fields[1]", content: .file(name: "a\"b.txt", contentType: "text/plain", data: Data("hi".utf8))),
        ], boundary: "XYZ")

        #expect(body.contentType == "multipart/form-data; boundary=XYZ")
        #expect(String(bytes: body.data, encoding: .utf8) == """
        --XYZ\r
        Content-Disposition: form-data; name="_method"\r
        \r
        PUT\r
        --XYZ\r
        Content-Disposition: form-data; name="fields[1]"; filename="a%22b.txt"\r
        Content-Type: text/plain\r
        \r
        hi\r
        --XYZ--\r

        """)
    }

    @Test func `each key of a refusal names its field, row and sub-field`() {
        #expect(FieldPath.from(errorKey: "fields.118") == FieldPath(fieldID: "118"))
        #expect(FieldPath.from(errorKey: "fields.118.postal_code") == FieldPath(fieldID: "118"))
        #expect(FieldPath.from(errorKey: "fields.150.1.values.151") == FieldPath(fieldID: "150", row: 1, childID: "151"))
        #expect(FieldPath.from(errorKey: "labels.118") == FieldPath(fieldID: "118"))
        #expect(FieldPath.from(errorKey: "label_wordings.118") == FieldPath(fieldID: "118"))
        #expect(FieldPath.from(errorKey: "new_choices.130.0") == FieldPath(fieldID: "130"))
        #expect(FieldPath.from(errorKey: "year_is_unknown.121") == FieldPath(fieldID: "121"))
        #expect(FieldPath.from(errorKey: "reminders.121.time") == FieldPath(fieldID: "121"))
        #expect(FieldPath.from(errorKey: "fields") == nil)
        #expect(FieldPath.from(errorKey: "contact") == nil)
    }
}
