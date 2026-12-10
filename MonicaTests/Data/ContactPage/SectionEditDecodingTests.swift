// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

extension FakeMonica {
    /// Joey's pages, as the app reads them.
    static func joeyPages() throws -> ContactPages {
        try JSONDecoder().decode(ApiDocument<ContactPagesResource>.self, from: Data(#"{"data":\#(joey.pages)}"#.utf8)).data.pages
    }

    /// One section of Joey's "General" page.
    static func joeySection(_ id: String) throws -> TemplateSection {
        try #require(joeyPages().pages.first?.sections.first { $0.id == id })
    }
}

/// What the pages answer says about editing each field since monicahq/monica#8160: `is_required`,
/// `input`, `offer` and `reminder_input`. See `specs/016-contact-section-edit/contracts/monica-api.md`, §1.
struct SectionEditDecodingTests {
    private func field(_ id: String, in section: String) throws -> TemplateField {
        try #require(FakeMonica.joeySection(section).fields.first { $0.id == id })
    }

    @Test func `a labelled phone reads its value, its label and the labels it offers`() throws {
        let phone = try field("f-phone", in: "s-connect")

        #expect(phone.input?.value == .string("+1 212 555 0100"))
        #expect(phone.input?.labelID == 31)
        #expect(phone.offer?.items.map(\.label) == ["Mobile", "Work", "Other"])
        #expect(phone.offer?.items.last?.takesWording == true)
        #expect(phone.offer?.items.first?.takesWording == false)
        #expect(phone.isRequired == false)
    }

    @Test func `a choice switched off that the contact holds is marked`() throws {
        let hobbies = try field("f-hobbies", in: "s-basics")

        #expect(hobbies.input?.value?.ints == [6, 9])
        #expect(hobbies.offer?.takesNewChoices == true)
        #expect(hobbies.offer?.items.first { $0.id == 9 }?.isActive == false)
        #expect(hobbies.offer?.items.first { $0.id == 6 }?.isActive == true)
    }

    @Test func `a number gives its bounds and a required field says so`() throws {
        let height = try field("f-height", in: "s-basics")
        let job = try field("f-job", in: "s-basics")

        #expect(height.input?.value == .number(178))
        #expect(height.offer?.min == 0)
        #expect(height.offer?.max == 300)
        #expect(job.isRequired == true)
    }

    @Test func `a birthday gives its unknown year, its reminder and what it takes`() throws {
        let birthday = try field("f-birthday", in: "s-dates")

        #expect(birthday.input?.yearIsUnknown == true)
        #expect(birthday.input?.monthIsUnknown == false)
        #expect(birthday.offer?.takesReminder == true)
        #expect(birthday.offer?.yearMayBeUnknown == true)
        #expect(birthday.reminderInput == ReminderInput(
            cadence: .yearly, interval: 1, time: "09:00", timezone: "America/New_York", name: nil
        ))
    }

    @Test func `a relation, a file and a repeater say what they take`() throws {
        let friend = try field("f-friend", in: "s-more")
        let agency = try field("f-agency", in: "s-more")
        let headshot = try field("f-headshot", in: "s-more")
        let agents = try field("f-agents", in: "s-more")

        #expect(friend.offer?.relation == .contact)
        #expect(agency.offer?.relation == .entity(typeID: "et-org", typeName: "Organization"))
        #expect(headshot.offer?.acceptedMimeTypes == ["application/pdf"])
        #expect(headshot.offer?.maxFileSize == 2000)
        #expect(headshot.offer?.uploadsAvailable == true)
        #expect(agents.offer?.rowsMax == 2)
        #expect(agents.offer?.rowFields?.map(\.id) == ["f-agent"])
        #expect(agents.rows?.first?.fields.first?.offer != nil)
    }

    @Test func `a hidden field and an answer before #8160 carry no offer`() throws {
        let notes = try field("f-notes", in: "s-basics")
        let legacy = try field("f-legacy", in: "s-basics")

        #expect(notes.offer == nil && notes.input == nil && notes.reminderInput == nil)
        #expect(legacy.offer == nil)
    }

    @Test func `a copy kept before this version still reads, without what editing needs`() throws {
        let old = Data("""
        {"pages":{"_0":{"pages":[{"id":"p","label":"General","sections":[{"id":"s","title":"Basics","fields":[\
        {"id":"f","label":"Nickname","type":"text","isHidden":false,"value":"Joe"}]}]}]}}}
        """.utf8)

        let content = try JSONDecoder().decode(ContactPartContent.self, from: old)

        guard case let .pages(pages) = content, let field = pages.pages.first?.sections.first?.fields.first else {
            Issue.record("Expected the pages, got \(content)")
            return
        }
        #expect(field.value == "Joe")
        #expect(field.input == nil && field.offer == nil && field.isRequired == nil)
    }

    @Test func `what editing needs is kept in the copy`() throws {
        let section = try FakeMonica.joeySection("s-dates")

        let copy = try JSONDecoder().decode(TemplateSection.self, from: JSONEncoder().encode(section))

        #expect(copy == section)
    }
}
