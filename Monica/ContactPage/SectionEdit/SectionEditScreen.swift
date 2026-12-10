// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// What the sheet editing a section asks of its view model. Each has a default doing nothing, for
/// previews.
struct SectionEditActions {
    var onSet: (FieldValue, FieldPath) -> Void = { _, _ in }
    var onAddRow: (String) -> Void = { _ in }
    var onRemoveRow: (Int, String) -> Void = { _, _ in }
    var onPickFile: (PickedFile, FieldPath) -> Void = { _, _ in }
    var onPickFailed: (FieldPath) -> Void = { _ in }
    var onRemoveFile: (FieldPath) -> Void = { _ in }
    var onLoadCountries: () -> Void = {}
    var onStartSearch: (FieldPath) -> Void = { _ in }
    var onSearch: (String) -> Void = { _ in }
    var onChoose: (RelatedRecord) -> Void = { _ in }
    var onEndSearch: () -> Void = {}
}

/// Connects `SectionEditScreen` to its `SectionEditViewModel`, and tells the page what happened.
struct SectionEditRoute: View {
    @State var viewModel: SectionEditViewModel
    /// Saved: the page shows the contact the instance answered and reads its pages again.
    let onSaved: (ContactSummary) -> Void
    /// The section is no longer on the instance: the page is read again.
    let onGone: () -> Void
    let onClose: () -> Void

    var body: some View {
        SectionEditScreen(
            state: viewModel.state,
            actions: SectionEditActions(
                onSet: { viewModel.set($0, at: $1) },
                onAddRow: { viewModel.addRow(to: $0) },
                onRemoveRow: { viewModel.removeRow($0, from: $1) },
                onPickFile: { viewModel.pick($0, at: $1) },
                onPickFailed: { viewModel.pickFailed(at: $0) },
                onRemoveFile: { viewModel.removeFile(at: $0) },
                onLoadCountries: { Task { await viewModel.loadCountries() } },
                onStartSearch: { viewModel.startSearch(at: $0) },
                onSearch: { query in Task { await viewModel.searchRecords(query) } },
                onChoose: { viewModel.choose($0) },
                onEndSearch: { viewModel.endSearch() }
            ),
            onSave: { Task { await saved(viewModel.save()) } },
            onTryAgain: { Task { await saved(viewModel.tryAgain()) } },
            onDismissFailure: { viewModel.dismissFailure() },
            onCancel: {
                if viewModel.cancel() {
                    onClose()
                }
            },
            onConfirmDiscard: onClose,
            onKeepEditing: { viewModel.keepEditing() },
            onGone: onGone,
            onAnnounced: { viewModel.announced() }
        )
    }

    private func saved(_ summary: ContactSummary?) {
        if let summary {
            onSaved(summary)
        }
    }
}

/// The sheet editing one section of a contact's page: a native form, one group per field, each
/// drawn with the control its type takes. Cancel and Save in the bar; while something typed would
/// be lost, or the save is under way, swiping the sheet down does not close it. Stateless. See
/// `specs/016-contact-section-edit/contracts/ui.md`.
struct SectionEditScreen: View {
    let state: SectionEditUiState
    var actions = SectionEditActions()
    var onSave: () -> Void = {}
    var onTryAgain: () -> Void = {}
    var onDismissFailure: () -> Void = {}
    var onCancel: () -> Void = {}
    var onConfirmDiscard: () -> Void = {}
    var onKeepEditing: () -> Void = {}
    var onGone: () -> Void = {}
    var onAnnounced: () -> Void = {}

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AccessibilityFocusState private var focus: FieldPath?

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                form
                    .onChange(of: state.refusals) {
                        refused(proxy)
                    }
            }
            .navigationTitle(Text(verbatim: sectionTitle(state.draft.title, locale: locale)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .navigationDestination(isPresented: Binding(get: { state.search != nil }, set: {
                if !$0 {
                    actions.onEndSearch()
                }
            })) {
                if let search = state.search {
                    RecordSearchView(search: search, actions: actions)
                }
            }
        }
        .interactiveDismissDisabled(state.draft.hasChanges || state.isSaving)
        // The VoiceOver escape gesture and Esc go through Cancel, which asks before losing text.
        .accessibilityAction(.escape) { onCancel() }
        .onChange(of: state.failure) { _, failure in
            // A refusal is said with the refused save; offline and other failures here.
            if let failure, failure.canTryAgain {
                announce(sectionFailureText(failure))
            }
        }
        .onChange(of: state.announcement) { _, announcement in
            if let announcement {
                announce(announcementText(announcement, locale: locale))
                onAnnounced()
            }
        }
        // An alert rather than an action sheet: on iOS 26 the sheet drops its cancel button, and
        // "Keep Editing" must stay visible.
        .alert(
            "section_edit_discard_title",
            isPresented: Binding(get: { state.isConfirmingDiscard }, set: {
                if !$0 {
                    onKeepEditing()
                }
            })
        ) {
            Button("section_edit_discard", role: .destructive, action: onConfirmDiscard)
            Button("section_edit_keep_editing", role: .cancel, action: onKeepEditing)
        } message: {
            Text("section_edit_discard_message")
        }
        .alert("section_edit_gone", isPresented: Binding(get: { state.isGone }, set: { _ in })) {
            Button("section_edit_ok", action: onGone)
        }
    }

    private var form: some View {
        Form {
            if state.staleSince != nil || state.failure != nil {
                Section {
                    if state.staleSince != nil {
                        StaleNoticeView(since: state.staleSince)
                    }
                    if let failure = state.failure {
                        failureMessage(failure)
                    }
                }
            }
            ForEach(state.draft.items) { item in
                itemView(item)
            }
            Section {} footer: {
                Text(verbatim: String(
                    format: localizedText("section_edit_footer %@", locale: locale),
                    locale: locale,
                    sectionTitle(state.draft.title, locale: locale)
                ))
            }
        }
        .disabled(state.isSaving)
        .scrollDismissesKeyboard(.interactively)
    }

    /// A refused save: the first problem scrolled into view, "The section was not saved." said
    /// first, then VoiceOver moved to that problem's field.
    private func refused(_ proxy: ScrollViewProxy) {
        if let first = state.focus {
            proxy.scrollTo(first.fieldID, anchor: .top)
        }
        var message = AttributedString(refusedText(state.failure, locale: locale))
        message.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(message).post()
        let first = state.focus
        Task {
            try? await Task.sleep(for: .milliseconds(700))
            focus = first
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("section_edit_cancel", action: onCancel)
                .disabled(state.isSaving)
        }
        ToolbarItem(placement: .confirmationAction) {
            if state.isSaving {
                ProgressView()
                    .accessibilityLabel(Text("section_edit_saving"))
            } else {
                Button(action: onSave) {
                    Text("section_edit_save")
                        .bold()
                }
                .disabled(!state.canSave)
                .accessibilityLabel(Text("section_edit_save_label"))
            }
        }
    }

    @ViewBuilder
    private func itemView(_ item: DraftItem) -> some View {
        switch item {
        case let .heading(_, text):
            Section {} header: {
                Text(verbatim: text)
                    .font(.headline)
                    .foregroundStyle(Color.ink)
                    .textCase(nil)
                    .accessibilityAddTraits(.isHeader)
            }
        case let .help(_, text):
            if !text.isEmpty {
                Section {} footer: {
                    Text(verbatim: text)
                }
            }
        case .divider:
            EmptyView()
        case let .readOnly(field, reason):
            Section {
                ReadOnlyFieldView(field: field, reason: reason)
            } header: {
                FieldHeader(label: field.label, isRequired: false)
            }
        case let .field(editable):
            if case let .rows(rows) = editable.value {
                RepeaterEditorView(
                    editable: editable, rows: rows, problems: state.problems, countries: state.countries, focus: $focus, actions: actions
                )
            } else {
                let path = FieldPath(fieldID: editable.id)
                Section {
                    FieldEditorView(
                        editable: editable,
                        path: path,
                        problem: state.problems[path],
                        countries: state.countries,
                        focus: $focus,
                        actions: actions
                    )
                } header: {
                    FieldHeader(label: editable.field.label, isRequired: editable.field.isRequired == true)
                } footer: {
                    FieldFooter(field: editable.field, problem: state.problems[path])
                }
            }
        }
    }

    /// Why the save did not happen, with Try again when sending it again can help.
    private func failureMessage(_ failure: EditFailure) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ErrorText(message: sectionFailureText(failure), withIcon: true)
            let layout = dynamicTypeSize
                .isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 16))
            layout {
                if failure.canTryAgain {
                    Button(action: onTryAgain) { TappableText("section_edit_try_again") }
                        .buttonStyle(.borderless)
                }
                Button(action: onDismissFailure) { TappableText("section_edit_dismiss") }
                    .buttonStyle(.borderless)
            }
            .font(.subheadline.weight(.semibold))
        }
        .padding(.vertical, 4)
    }

    private func sectionFailureText(_ failure: EditFailure) -> String {
        failure == .offline ? localizedText("section_edit_offline", locale: locale) : failureText(failure)
    }

    private func announce(_ message: String) {
        AccessibilityNotification.Announcement(message).post()
    }
}

/// The label over a field's group, with "Required" for a field that cannot stay empty: a star seen,
/// the word heard.
struct FieldHeader: View {
    let label: String
    let isRequired: Bool

    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: 4) {
            Text(verbatim: label)
            if isRequired {
                Text(verbatim: "*")
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: fieldLabelText(label, isRequired: isRequired, locale: locale)))
        .accessibilityAddTraits(.isHeader)
    }
}

/// The words of a small text button, with the 44-point touch area every button has.
struct TappableText: View {
    let key: LocalizedStringKey

    init(_ key: LocalizedStringKey) {
        self.key = key
    }

    var body: some View {
        Text(key)
            .frame(minWidth: 44, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
    }
}

/// Under a field's group: its help text, then what is wrong with it.
struct FieldFooter: View {
    let field: TemplateField
    let problem: FieldProblem?

    @Environment(\.locale) private var locale

    var body: some View {
        let help = field.helpText.flatMap { $0.isEmpty ? nil : $0 }
        let bounds = field.type == "number" ? boundsText(min: field.offer?.min, max: field.offer?.max, locale: locale) : nil
        if help != nil || bounds != nil || problem != nil {
            VStack(alignment: .leading, spacing: 4) {
                if let help {
                    Text(verbatim: help)
                }
                if let bounds {
                    Text(verbatim: bounds)
                }
                if let problem {
                    ErrorText(message: problemText(problem, locale: locale))
                }
            }
        }
    }
}

/// A field that cannot be changed here: its value as the page shows it, and why.
struct ReadOnlyFieldView: View {
    let field: TemplateField
    let reason: ReadOnlyReason

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            switch reason {
            case .hidden:
                Text("contact_hidden_value")
                    .foregroundStyle(Color.groupedMuted)
            case .notHere, .onTheWeb:
                if let value = field.value, !value.isEmpty {
                    Text(verbatim: value)
                        .foregroundStyle(Color.ink)
                }
                Text(reason == .onTheWeb ? "section_edit_on_the_web" : "section_edit_not_here")
                    .font(.footnote)
                    .foregroundStyle(Color.groupedMuted)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}
