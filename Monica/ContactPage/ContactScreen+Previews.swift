// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

#if DEBUG
    import SwiftUI

    // The contact page's states, as `ContactViewModel` produces them, to check by eye in light, dark,
    // French and at the largest text size. The parts are the fake instance's answers for the design's
    // Chandler Bing and Ross Geller.

    @MainActor
    private enum Sample {
        static let now = Date(timeIntervalSince1970: 1_796_212_800) // 2026-12-02

        static func decode<Value: Decodable>(_ json: String) -> Value? {
            try? JSONDecoder().decode(Value.self, from: Data(json.utf8))
        }

        static func page(_ items: [String]) -> String {
            #"{"data":[\#(items.joined(separator: ","))],"meta":{"page":1,"total":\#(items.count)}}"#
        }

        static func state(_ sheet: FakeMonica.ContactSheet, id: String) -> ContactUiState {
            var state = ContactUiState(vaultID: "personal")
            if let contact: ApiDocument<ContactSummaryResource> = decode(#"{"data":\#(sheet.contact)}"#) {
                state.contact = .loaded(contact.data.summary, staleSince: nil)
            }
            if let pages: ApiDocument<ContactPagesResource> = decode(#"{"data":\#(sheet.pages)}"#) {
                state.pages = .loaded(pages.data.pages, staleSince: nil)
            }
            if let dates: ApiPage<ReminderDateResource> = decode(page(sheet.reminderDates)),
               let reminders: ApiPage<ReminderResource> = decode(page(sheet.reminders))
            {
                state.reminders = .loaded(
                    contactReminders(dates: dates.items, reminders: reminders.items, today: Day(year: 2026, month: 12, day: 2)),
                    staleSince: nil
                )
            }
            if let links: ApiPage<RelationshipResource> = decode(page(sheet.relationships)),
               let types: ApiPage<RelationshipTypeResource> = decode(page(FakeMonica.relationshipTypes))
            {
                state.relationships = .loaded(
                    contactRelationships(contactID: id, relationships: links.items, types: types.items),
                    staleSince: nil
                )
            }
            if let groups: ApiList<MembershipResource> = decode(#"{"data":[\#(sheet.groups.joined(separator: ","))]}"#) {
                state.groups = .loaded(ContactGroups(memberships: groups.items.map(\.membership)), staleSince: nil)
            }
            if let events: ApiPage<LifeEventResource> = decode(page(Array(sheet.lifeEvents.prefix(ContactTimeline.rowsShown)))) {
                let timeline = ContactTimeline(
                    events: events.items.map { $0.event(contactID: id) }, total: sheet.lifeEvents.count,
                    upcoming: sheet.upcomingLifeEvents.count
                )
                state.timeline = .loaded(timeline, staleSince: nil)
            }
            return state
        }

        static let chandler = state(FakeMonica.chandler, id: "chandlerbing")
        static let ross = state(FakeMonica.ross, id: "rossgeller")

        /// Chandler's "General" page, holding every field type (`specs/010-contact-page-fields`).
        static let general = with { $0.tab = .page("p-general") }

        /// A field as an instance before monicahq/monica#8129 writes it: none of the details.
        static func older(_ field: TemplateField) -> TemplateField {
            TemplateField(
                id: field.id, label: field.label, type: field.type, isHidden: field.isHidden, value: field.value,
                rawValue: field.rawValue, file: nil, rows: field.rows.map { $0.map { FieldRow(id: $0.id, fields: $0.fields.map(older)) } }
            )
        }

        static var lease: TemplateFile? {
            general.selectedPage?.sections.flatMap(\.fields).first { $0.id == "f-lease" }?.file
        }

        static func with(_ change: (inout ContactUiState) -> Void, from state: ContactUiState = chandler) -> ContactUiState {
            var state = state
            change(&state)
            return state
        }
    }

    @MainActor
    private func screen(_ state: ContactUiState) -> some View {
        NavigationStack {
            ContactScreen(
                state: state,
                onBack: {}, onTab: { _ in }, onTryAgain: {}, onRetry: { _ in }, onSelectTab: { _ in }, onFilter: { _ in },
                onOpenContact: { _ in }, onAction: { _ in }, onDismissNotice: {},
                // Edit is active once the contact is known, as on the page.
                onEdit: state.contact.value == nil ? nil : {},
                now: Sample.now
            )
        }
    }

    // MARK: The contact

    #Preview("Overview") {
        screen(Sample.chandler)
    }

    #Preview("Overview, dark") {
        screen(Sample.chandler)
            .preferredColorScheme(.dark)
    }

    #Preview("Overview, largest text") {
        screen(Sample.chandler)
            .dynamicTypeSize(.accessibility5)
    }

    #Preview("Overview, French") {
        screen(Sample.chandler)
            .environment(\.locale, Locale(identifier: "fr_FR"))
    }

    #Preview("Loading") {
        screen(ContactUiState())
    }

    #Preview("Failed") {
        screen(ContactUiState(contact: .failed(.unreachable)))
    }

    #Preview("Not found, dark") {
        screen(ContactUiState(contact: .notFound))
            .preferredColorScheme(.dark)
    }

    #Preview("Offline") {
        screen(Sample.with { $0.pages = .loaded(
            $0.pages.value ?? ContactPages(pages: []),
            staleSince: Sample.now.addingTimeInterval(-3 * 3600)
        ) })
    }

    #Preview("Me, partial, archived, no age") {
        screen(Sample.with { state in
            state.contact = .loaded(ContactSummary(
                id: "me", name: "Regis Freyd", hasPhoto: false, isFavourite: false, isPartial: true, isArchived: true, isMe: true,
                age: nil, templateName: nil, lastInTouch: nil, updatedAt: nil
            ), staleSince: nil)
        })
    }

    // MARK: Overview blocks

    #Preview("Every block empty (Ross)") {
        screen(Sample.ross)
    }

    #Preview("Blocks loading and failed, groups off") {
        screen(Sample.with { state in
            state.reminders = .loading
            state.relationships = .failed(.unreachable)
            state.groups = .unavailable
            state.timeline = .failed(.timeout)
        })
    }

    #Preview("Overdue filter, dark") {
        screen(Sample.with { $0.reminderFilter = .overdue })
            .preferredColorScheme(.dark)
    }

    #Preview("Today filter, empty") {
        screen(Sample.with { $0.reminderFilter = .today })
    }

    // MARK: Tabs

    #Preview("Ways to connect") {
        screen(Sample.with { $0.tab = .page("p-connect") })
    }

    #Preview("General, dark, largest text") {
        screen(Sample.with { $0.tab = .page("p-general") })
            .preferredColorScheme(.dark)
            .dynamicTypeSize(.accessibility5)
    }

    #Preview("Ross's single page, French") {
        screen(Sample.with({ $0.tab = .page("p-work") }, from: Sample.ross))
            .environment(\.locale, Locale(identifier: "fr_FR"))
    }

    // MARK: Every field type (specs/010-contact-page-fields)

    #Preview("Every field type") {
        screen(Sample.general)
    }

    #Preview("Every field type, dark") {
        screen(Sample.general)
            .preferredColorScheme(.dark)
    }

    #Preview("Every field type, French") {
        screen(Sample.general)
            .environment(\.locale, Locale(identifier: "fr_FR"))
    }

    #Preview("Every field type, largest text") {
        screen(Sample.general)
            .dynamicTypeSize(.accessibility5)
    }

    #Preview("Every field type, older instance") {
        screen(Sample.with({ state in
            let pages = state.pages.value?.pages.map { page in
                TemplatePage(id: page.id, key: page.key, label: page.label, sections: page.sections.map { section in
                    TemplateSection(id: section.id, title: section.title, fields: section.fields.map(Sample.older))
                })
            }
            state.pages = .loaded(ContactPages(pages: pages ?? []), staleSince: nil)
        }, from: Sample.general))
    }

    #Preview("Opening a file") {
        screen(Sample.with({ state in
            if let lease = Sample.lease {
                state.preview = .loading(lease)
            }
        }, from: Sample.general))
    }

    #Preview("File not available, dark") {
        screen(Sample.with({ state in
            if let lease = Sample.lease {
                state.preview = .failed(lease, .offline)
            }
        }, from: Sample.general))
            .preferredColorScheme(.dark)
    }

    #Preview("Images full screen") {
        let images = Sample.general.selectedPage?.images ?? []
        ImageGalleryView(gallery: Gallery(images: images, index: 1), images: [:], onShow: { _ in }, onClose: {})
    }

    #Preview("Work: a page with no section") {
        screen(Sample.with { $0.tab = .page("p-work") })
    }

    #Preview("Empty page") {
        screen(Sample.with { state in
            state.pages = .loaded(ContactPages(pages: [TemplatePage(id: "p", key: nil, label: "Notes", sections: [])]), staleSince: nil)
            state.tab = .page("p")
        })
    }

    #Preview("Relationships") {
        screen(Sample.with { $0.tab = .relationships })
    }

    #Preview("Relationships, dark") {
        screen(Sample.with { $0.tab = .relationships })
            .preferredColorScheme(.dark)
    }

    // MARK: Quick actions

    #Preview("No app notice") {
        screen(Sample.with { $0.notice = .noApp })
    }

    #Preview("No way to reach them, largest text") {
        screen(Sample.ross)
            .dynamicTypeSize(.accessibility3)
    }

    // MARK: Favourite star (specs/012-contact-favorite)

    #Preview("Star: not a favourite") {
        screen(Sample.ross)
    }

    #Preview("Star: not a favourite, dark") {
        screen(Sample.ross)
            .preferredColorScheme(.dark)
    }

    #Preview("Star: saving") {
        screen(Sample.with { $0.favourite = .saving(wanted: false) })
    }

    #Preview("Star: saving, dark") {
        screen(Sample.with({ $0.favourite = .saving(wanted: true) }, from: Sample.ross))
            .preferredColorScheme(.dark)
    }

    #Preview("Star: offline") {
        screen(Sample.with({ $0.favourite = .failed(.offline) }, from: Sample.ross))
    }

    #Preview("Star: offline, dark") {
        screen(Sample.with({ $0.favourite = .failed(.offline) }, from: Sample.ross))
            .preferredColorScheme(.dark)
    }

    #Preview("Star: could not change, French") {
        screen(Sample.with { $0.favourite = .failed(.other(.unexpectedAnswer)) })
            .environment(\.locale, Locale(identifier: "fr_FR"))
    }

    #Preview("Star: offline, largest text") {
        screen(Sample.with({ $0.favourite = .failed(.offline) }, from: Sample.ross))
            .dynamicTypeSize(.accessibility3)
    }

    #Preview("Star: could not change, dark") {
        screen(Sample.with { $0.favourite = .failed(.other(.unexpectedAnswer)) })
            .preferredColorScheme(.dark)
    }
#endif
