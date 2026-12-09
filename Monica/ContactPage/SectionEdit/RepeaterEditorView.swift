// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// A repeating field: one group per row titled "Agents 1", "Agents 2"…, each with a visible Remove
/// button, then "Add another", or the line saying the field is full. Stateless. See
/// `specs/016-contact-section-edit/contracts/ui.md`, "Repeater".
struct RepeaterEditorView: View {
    let editable: EditableField
    let rows: [RowDraft]
    let problems: [FieldPath: FieldProblem]
    let countries: SectionEditUiState.CountryList
    var focus: AccessibilityFocusState<FieldPath?>.Binding
    let actions: SectionEditActions

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private func problemHint(_ path: FieldPath) -> Text {
        Text(verbatim: problems[path].map { problemText($0, locale: locale) } ?? "")
    }

    private var field: TemplateField {
        editable.field
    }

    private var isFull: Bool {
        field.offer?.rowsMax.map { rows.count >= $0 } ?? false
    }

    var body: some View {
        let path = FieldPath(fieldID: editable.id)
        Section {
            if rows.isEmpty {
                Text("section_edit_no_rows")
                    .foregroundStyle(Color.groupedMuted)
            }
        } header: {
            FieldHeader(label: field.label, isRequired: field.isRequired == true)
                .accessibilityAddTraits(.isHeader)
        }
        ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
            let title = rowTitle(field.label, number: index + 1, locale: locale)
            Section {
                ForEach(row.items) { item in
                    child(item, row: index)
                }
            } header: {
                let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
                layout {
                    Text(verbatim: title)
                    Spacer(minLength: 0)
                    Button(role: .destructive) { actions.onRemoveRow(index, editable.id) } label: { TappableText("section_edit_remove") }
                        .font(.footnote.weight(.semibold))
                        .textCase(nil)
                        .buttonStyle(.borderless)
                        .accessibilityLabel(Text(verbatim: String(
                            format: localizedText("section_edit_remove_choice %@", locale: locale), locale: locale, title
                        )))
                }
            }
        }
        Section {
            if isFull {
                Text("section_edit_rows_full")
                    .foregroundStyle(Color.groupedMuted)
                    .accessibilityFocused(focus, equals: path)
                    .accessibilityHint(problemHint(path))
            } else {
                Button {
                    actions.onAddRow(editable.id)
                } label: {
                    Label("section_edit_add_another", systemImage: "plus.circle.fill")
                }
                .accessibilityFocused(focus, equals: path)
                .accessibilityHint(problemHint(path))
            }
        } footer: {
            FieldFooter(field: field, problem: problems[path])
        }
    }

    @ViewBuilder
    private func child(_ item: DraftItem, row: Int) -> some View {
        switch item {
        case let .heading(_, text):
            Text(verbatim: text)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
        case let .help(_, text):
            if !text.isEmpty {
                Text(verbatim: text)
                    .font(.footnote)
                    .foregroundStyle(Color.groupedMuted)
            }
        case .divider:
            EmptyView()
        case let .readOnly(childField, reason):
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: childField.label)
                    .font(.footnote)
                    .foregroundStyle(Color.groupedMuted)
                ReadOnlyFieldView(field: childField, reason: reason)
            }
        case let .field(child):
            let path = FieldPath(fieldID: editable.id, row: row, childID: child.id)
            FieldHeader(label: child.field.label, isRequired: child.field.isRequired == true)
                .font(.footnote)
                .foregroundStyle(Color.groupedMuted)
            FieldEditorView(
                editable: child, path: path, problem: problems[path], countries: countries, focus: focus, actions: actions
            )
            if let problem = problems[path] {
                ErrorText(message: problemText(problem, locale: locale))
            }
        }
    }
}
