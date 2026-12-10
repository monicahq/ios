// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

#if DEBUG
    import SwiftUI

    // The sheet editing a section, as `specs/016-contact-section-edit/contracts/ui.md` draws it, from
    // the sections of the fake instance's Joey Tribbiani: every type, light and dark, French and at
    // an accessibility text size.

    @MainActor
    private enum Sample {
        static func section(_ id: String) -> TemplateSection {
            let json = #"{"data":\#(FakeMonica.joey.pages)}"#
            let pages = try? JSONDecoder().decode(ApiDocument<ContactPagesResource>.self, from: Data(json.utf8))
            return pages?.data.pages.pages.flatMap(\.sections).first { $0.id == id } ?? TemplateSection(id: id, title: "", fields: [])
        }

        static func state(_ id: String, _ change: (inout SectionEditUiState) -> Void = { _ in }) -> SectionEditUiState {
            var state = SectionEditUiState(draft: SectionDraft(section: section(id)), staleSince: nil)
            change(&state)
            return state
        }
    }

    #Preview("Simple types") {
        SectionEditScreen(state: Sample.state("s-basics"))
    }

    #Preview("Simple types, dark, French") {
        SectionEditScreen(state: Sample.state("s-basics"))
            .preferredColorScheme(.dark)
            .environment(\.locale, Locale(identifier: "fr_FR"))
    }

    #Preview("Required, emptied, problems after a refusal") {
        SectionEditScreen(state: Sample.state("s-basics") { state in
            state.draft.set(.text(""), at: FieldPath(fieldID: "f-job"))
            state.draft.set(.number("400"), at: FieldPath(fieldID: "f-height"))
            state.draft.set(.text("Joseph"), at: FieldPath(fieldID: "f-nickname"))
            state.problems = state.draft.check()
            state.problems[FieldPath(fieldID: "f-nickname")] = .instance("The nickname field must not be greater than 25 characters.")
            state.failure = .refused("The contact is locked.")
        })
    }

    #Preview("Offline, not up to date") {
        SectionEditScreen(state: Sample.state("s-basics") { state in
            state.staleSince = .now.addingTimeInterval(-3 * 86400)
            state.draft.set(.text("Joseph"), at: FieldPath(fieldID: "f-nickname"))
            state.failure = .offline
        })
    }

    #Preview("Saving") {
        SectionEditScreen(state: Sample.state("s-basics") { state in
            state.draft.set(.text("Joseph"), at: FieldPath(fieldID: "f-nickname"))
            state.isSaving = true
        })
    }

    #Preview("Ways to reach, address") {
        SectionEditScreen(state: Sample.state("s-connect"))
    }

    #Preview("Dates, reminder on, year unknown") {
        SectionEditScreen(state: Sample.state("s-dates"))
    }

    #Preview("Dates, reminder removed, dark") {
        SectionEditScreen(state: Sample.state("s-dates") { state in
            let path = FieldPath(fieldID: "f-birthday")
            if case var .date(date) = state.draft.editable(at: path)?.value {
                date.reminder?.isOn = false
                state.draft.set(.date(date), at: path)
            }
        })
        .preferredColorScheme(.dark)
    }

    #Preview("Relations, file, rows at their maximum") {
        SectionEditScreen(state: Sample.state("s-more") { state in
            state.draft.addRow(to: "f-agents")
        })
    }

    #Preview("File picked, uploads") {
        SectionEditScreen(state: Sample.state("s-more") { state in
            let path = FieldPath(fieldID: "f-headshot")
            state.draft.set(
                .file(FileDraft(
                    kept: nil,
                    picked: PickedFile(name: "headshot-2026.pdf", mimeType: "application/pdf", data: Data(count: 48000))
                )),
                at: path
            )
        })
    }

    #Preview("Search of a contact") {
        NavigationStack {
            RecordSearchView(
                search: RecordSearch(
                    path: FieldPath(fieldID: "f-friend"),
                    target: .contact,
                    query: "chan",
                    results: [RelatedRecord(
                        kind: .contact, id: "chandlerbing", name: "Chandler Bing", initials: nil, colour: nil, isPartial: false,
                        entityType: nil
                    )]
                ),
                actions: SectionEditActions()
            )
        }
    }

    #Preview("Countries") {
        NavigationStack {
            CountryListView(
                countries: .loaded([
                    Country(code: "US", name: "United States", isFavourite: true),
                    Country(code: "FR", name: "France", isFavourite: false),
                    Country(code: "US", name: "United States", isFavourite: false),
                ]),
                selected: "FR",
                onLoad: {},
                onPick: { _ in }
            )
        }
    }

    #Preview("Simple types, largest text") {
        SectionEditScreen(state: Sample.state("s-basics"))
            .dynamicTypeSize(.accessibility3)
    }
#endif
