// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The controls of one field in the sheet, drawn as its type asks: rows of the form's group, the
/// group's header and footer drawn by the sheet. Stateless but for the words of a new choice being
/// typed. See `specs/016-contact-section-edit/research.md`, R4.
struct FieldEditorView: View {
    let editable: EditableField
    let path: FieldPath
    let problem: FieldProblem?
    let countries: SectionEditUiState.CountryList
    var focus: AccessibilityFocusState<FieldPath?>.Binding
    let actions: SectionEditActions

    @Environment(\.locale) private var locale

    private var field: TemplateField {
        editable.field
    }

    private var storedReminderIsOn: Bool {
        if case let .date(stored) = editable.baseline {
            stored.reminder?.isOn == true
        } else {
            false
        }
    }

    private var isRequired: Bool {
        field.isRequired == true
    }

    /// The control's name, with "required" and its problem, so the problem is heard with it even
    /// with hints switched off.
    private var spokenLabel: Text {
        Text(verbatim: spokenText)
    }

    private var spokenText: String {
        let label = fieldLabelText(field.label, isRequired: isRequired, locale: locale)
        return [label, problem.map { problemText($0, locale: locale) }].compactMap(\.self).joined(separator: ". ")
    }

    /// Said after the control, for a button whose own words name what it does.
    private var hint: Text {
        Text(verbatim: problem.map { problemText($0, locale: locale) } ?? "")
    }

    private func set(_ value: FieldValue) {
        actions.onSet(value, path)
    }

    var body: some View {
        switch editable.value {
        case let .text(text):
            textField(text, label: nil)
        case let .labelled(text, label):
            labelPicker(label, text: text)
            textField(text, label: label)
        case let .number(text):
            TextField(field.label, text: Binding(get: { text }, set: { set(.number($0)) }))
                .keyboardType(.decimalPad)
                .accessibilityFocused(focus, equals: path)
                .accessibilityLabel(spokenLabel)
        case let .duration(hours, minutes):
            DurationEditor(spoken: spokenText, hours: hours, minutes: minutes, path: path, focus: focus) {
                set(.duration(hours: $0, minutes: $1))
            }
        case let .yesNo(answer):
            yesNo(answer)
        case let .choice(id):
            choice(id)
        case let .choices(choices):
            ChoicesEditor(field: field, choices: choices, path: path, focus: focus, hint: hint) { set(.choices($0)) }
        case let .address(address):
            AddressEditorView(
                field: field, address: address, countries: countries, path: path, focus: focus, hint: hint,
                onChange: { set(.address($0)) }, onLoadCountries: actions.onLoadCountries
            )
        case let .date(date):
            DateEditorView(
                field: field, date: date, storedReminderIsOn: storedReminderIsOn, path: path, focus: focus, hint: hint
            ) { set(.date($0)) }
        case let .relation(record):
            relation(record)
        case let .file(file):
            FileEditorView(
                field: field, file: file, path: path, focus: focus, hint: hint,
                onPick: { actions.onPickFile($0, path) },
                onPickFailed: { actions.onPickFailed(path) },
                onRemove: { actions.onRemoveFile(path) }
            )
        case .rows:
            // Drawn by the sheet, one group per row.
            EmptyView()
        }
    }

    // MARK: Text

    /// The text of a field, with the label it keeps for a labelled one.
    private func textField(_ text: String, label: LabelChoice?) -> some View {
        TextField(
            field.label,
            text: Binding(get: { text }, set: { typed in set(label.map { .labelled(typed, $0) } ?? .text(typed)) }),
            axis: field.type == "textarea" ? .vertical : .horizontal
        )
        .lineLimit(field.type == "textarea" ? 3 ... 10 : 1 ... 1)
        .keyboardType(keyboard)
        .textContentType(contentType)
        .textInputAutocapitalization(["url", "email"].contains(field.type) ? .never : .sentences)
        .autocorrectionDisabled(["url", "email", "phone"].contains(field.type))
        .accessibilityFocused(focus, equals: path)
        .accessibilityLabel(spokenLabel)
    }

    private var keyboard: UIKeyboardType {
        switch field.type {
        case "url": .URL
        case "email": .emailAddress
        case "phone": .phonePad
        default: .default
        }
    }

    private var contentType: UITextContentType? {
        switch field.type {
        case "url": .URL
        case "email": .emailAddress
        case "phone": .telephoneNumber
        default: nil
        }
    }

    // MARK: Labels

    /// The label of a phone, an email or an address, and its own words when the label takes some.
    @ViewBuilder
    private func labelPicker(_ label: LabelChoice, text: String) -> some View {
        let items = offeredItems(holding: label.labelID.map { [$0] } ?? [])
        Picker(selection: Binding(get: { label.labelID }, set: { set(.labelled(text, LabelChoice(labelID: $0, wording: ""))) })) {
            Text("section_edit_none").tag(Int?.none)
            ForEach(items, id: \.id) { item in
                Text(verbatim: item.label).tag(Int?.some(item.id))
            }
        } label: {
            Text("section_edit_label_picker")
        }
        .pickerStyle(.menu)
        if items.first(where: { $0.id == label.labelID })?.takesWording == true {
            TextField(
                localizedText("section_edit_label_wording", locale: locale),
                text: Binding(get: { label.wording }, set: { set(.labelled(text, LabelChoice(labelID: label.labelID, wording: $0))) })
            )
        }
    }

    /// The items offered, a switched-off one only while the contact holds it.
    private func offeredItems(holding held: [Int]) -> [OfferedItem] {
        (field.offer?.items ?? []).filter { $0.isActive || held.contains($0.id) }
    }

    // MARK: Choices

    private func yesNo(_ answer: Bool?) -> some View {
        Picker(selection: Binding(get: { answer }, set: { set(.yesNo($0)) })) {
            Text("section_edit_yes").tag(Bool?.some(true))
            Text("section_edit_no").tag(Bool?.some(false))
            if !isRequired {
                Text("section_edit_not_set").tag(Bool?.none)
            }
        } label: {
            Text(verbatim: field.label)
        }
        .pickerStyle(.segmented)
        .accessibilityFocused(focus, equals: path)
        .accessibilityLabel(spokenLabel)
    }

    @ViewBuilder
    private func choice(_ id: Int?) -> some View {
        if field.type == "radio" {
            choicePicker(id)
                .pickerStyle(.inline)
        } else {
            choicePicker(id)
                .pickerStyle(.menu)
        }
    }

    private func choicePicker(_ id: Int?) -> some View {
        let items = offeredItems(holding: id.map { [$0] } ?? [])
        return Picker(selection: Binding(get: { id }, set: { set(.choice($0)) })) {
            if !isRequired || id == nil {
                Text("section_edit_none").tag(Int?.none)
            }
            ForEach(items, id: \.id) { item in
                Text(verbatim: item.isActive ? item
                    .label : "\(item.label) (\(localizedText("section_edit_no_longer_offered", locale: locale)))")
                    .tag(Int?.some(item.id))
            }
        } label: {
            Text(verbatim: field.label)
        }
        .labelsHidden()
        .accessibilityFocused(focus, equals: path)
        .accessibilityLabel(spokenLabel)
    }

    // MARK: Relation

    @ViewBuilder
    private func relation(_ record: RelatedRecord?) -> some View {
        if let record {
            RelationRowView(label: field.label, record: record, opensContactID: nil, onOpen: { _ in })
            Button("section_edit_change") { actions.onStartSearch(path) }
                .accessibilityFocused(focus, equals: path)
                .accessibilityHint(hint)
            Button("section_edit_remove", role: .destructive) { set(.relation(nil)) }
        } else {
            Button("section_edit_choose") { actions.onStartSearch(path) }
                .accessibilityFocused(focus, equals: path)
                .accessibilityHint(hint)
        }
    }
}

/// Hours and minutes side by side, one under the other at accessibility sizes.
private struct DurationEditor: View {
    /// The field's name and its problem.
    let spoken: String
    let hours: String
    let minutes: String
    let path: FieldPath
    var focus: AccessibilityFocusState<FieldPath?>.Binding
    let onChange: (String, String) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.locale) private var locale

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
        layout {
            part("section_edit_hours", isHours: true)
                .accessibilityFocused(focus, equals: path)
            part("section_edit_minutes", isHours: false)
        }
    }

    private func part(_ key: String, isHours: Bool) -> some View {
        let name = localizedText(key, locale: locale)
        return LabeledContent {
            TextField(
                name,
                text: Binding(get: { isHours ? hours : minutes }, set: { isHours ? onChange($0, minutes) : onChange(hours, $0) })
            )
            .keyboardType(.numberPad)
            .multilineTextAlignment(.trailing)
            .accessibilityLabel(Text(verbatim: "\(name), \(spoken)"))
        } label: {
            Text(verbatim: name)
        }
    }
}

/// The items of a multiple choice, each ticked or not, then the new choices typed, and a way to add
/// one when the field takes new choices.
private struct ChoicesEditor: View {
    let field: TemplateField
    let choices: ChoiceSet
    let path: FieldPath
    var focus: AccessibilityFocusState<FieldPath?>.Binding
    let hint: Text
    let onChange: (ChoiceSet) -> Void

    @State private var newChoice = ""
    @Environment(\.locale) private var locale

    private var items: [OfferedItem] {
        field.offer?.items ?? []
    }

    var body: some View {
        let shown = items.filter { $0.isActive || choices.ids.contains($0.id) }
        ForEach(Array(shown.enumerated()), id: \.element.id) { index, item in
            if index == 0 {
                row(item)
                    .accessibilityFocused(focus, equals: path)
            } else {
                row(item)
            }
        }
        newChoices
        if field.offer?.takesNewChoices == true {
            HStack {
                TextField(localizedText("section_edit_add_choice", locale: locale), text: $newChoice)
                    .onSubmit(add)
                Button(action: add) { TappableText("section_edit_add") }
                    .buttonStyle(.borderless)
                    .disabled(newChoice.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func row(_ item: OfferedItem) -> some View {
        let isPicked = choices.ids.contains(item.id)
        return Button {
            onChange(choices.toggling(item.id, in: items))
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: item.label)
                        .foregroundStyle(Color.ink)
                    if !item.isActive {
                        Text("section_edit_no_longer_offered")
                            .font(.footnote)
                            .foregroundStyle(Color.groupedMuted)
                    }
                }
                Spacer(minLength: 0)
                if isPicked {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.action)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(isPicked ? .isSelected : [])
        .accessibilityHint(hint)
    }

    /// The new choices typed, each with a way to take it back.
    private var newChoices: some View {
        ForEach(choices.new, id: \.self) { wording in
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: wording)
                        .foregroundStyle(Color.ink)
                    Text("section_edit_new_choice")
                        .font(.footnote)
                        .foregroundStyle(Color.groupedMuted)
                }
                Spacer(minLength: 0)
                Button {
                    onChange(choices.removingNew(wording))
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .foregroundStyle(Color.groupedMuted)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text(verbatim: String(
                    format: localizedText("section_edit_remove_choice %@", locale: locale), locale: locale, wording
                )))
            }
        }
    }

    private func add() {
        let wording = newChoice.trimmingCharacters(in: .whitespaces)
        guard !wording.isEmpty else { return }
        onChange(choices.adding(wording, in: items))
        newChoice = ""
    }
}
