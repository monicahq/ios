// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// Connects `ContactEditScreen` to its `ContactEditViewModel`, and tells the page what changed.
struct ContactEditRoute: View {
    @State var viewModel: ContactEditViewModel
    /// The name was saved: the page shows the contact the instance answered, and the sheet closes.
    let onSaved: (ContactSummary) -> Void
    /// The contact was deleted: the sheet and the page close.
    let onDeleted: () -> Void
    let onClose: () -> Void

    var body: some View {
        ContactEditScreen(
            state: viewModel.state,
            onChange: { viewModel.change($0, to: $1) },
            onChangeNameOrder: { viewModel.changeNameOrder($0) },
            onSaveName: { Task { await saved(viewModel.saveName()) } },
            onAskDelete: { viewModel.askDelete() },
            onConfirmDelete: { Task { await viewModel.confirmDelete() } },
            onCancelDelete: { viewModel.cancelDelete() },
            onTryAgain: { Task { await saved(viewModel.tryAgain()) } },
            onDismissFailure: { viewModel.dismissFailure() },
            onCancel: {
                if viewModel.cancel() {
                    onClose()
                }
            },
            onConfirmDiscard: onClose,
            onKeepEditing: { viewModel.keepEditing() }
        )
        .onChange(of: viewModel.state.deleted) { _, deleted in
            if deleted {
                onDeleted()
            }
        }
    }

    private func saved(_ summary: ContactSummary?) {
        if let summary {
            onSaved(summary)
        }
    }
}

/// The "Edit contact" sheet: the web's Edit contact page, section by section, as cards. Stateless.
///
/// Drawn as the New vault sheet is (opaque background, its own Cancel). While something typed would
/// be lost, or a change is under way, swiping the sheet down does not close it. See
/// `specs/014-contact-edit/contracts/ui.md`.
struct ContactEditScreen: View {
    let state: ContactEditUiState
    let onChange: (NameField, String) -> Void
    let onChangeNameOrder: (NameOrder?) -> Void
    let onSaveName: () -> Void
    let onAskDelete: () -> Void
    let onConfirmDelete: () -> Void
    let onCancelDelete: () -> Void
    let onTryAgain: () -> Void
    let onDismissFailure: () -> Void
    let onCancel: () -> Void
    let onConfirmDiscard: () -> Void
    let onKeepEditing: () -> Void

    @FocusState private var focus: NameField?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                StaleNoticeView(since: state.staleSince)
                nameCard
                deleteCard
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.groupedPage)
        .interactiveDismissDisabled(state.hasUnsavedChanges || state.isRunning)
        // The VoiceOver escape gesture and Esc go through Cancel, which asks before losing text.
        .accessibilityAction(.escape) { onCancel() }
        .onChange(of: state.fieldErrors) {
            // The first part refused, in the order shown, takes the focus; its message is said.
            if let field = NameField.shownOrder.first(where: { state.fieldErrors[$0] != nil }) {
                focus = field
                announce(state.fieldErrors[field])
            }
        }
        .onChange(of: state.failed) { _, failed in
            announce(failed.map { failureText($0.failure) })
        }
        // An alert rather than an action sheet: on iOS 26 the sheet drops its cancel button, and
        // "Keep editing" must stay visible.
        .alert(
            "contact_edit_discard_title",
            isPresented: Binding(get: { state.isConfirmingDiscard }, set: {
                if !$0 {
                    onKeepEditing()
                }
            })
        ) {
            Button("contact_edit_discard", role: .destructive, action: onConfirmDiscard)
            Button("contact_edit_keep_editing", role: .cancel, action: onKeepEditing)
        } message: {
            Text("contact_edit_discard_message")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button("contact_edit_cancel", action: onCancel)
                .buttonStyle(TextButtonStyle())
                .padding(.leading, -12)
            Text("contact_edit_title")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
            Text("contact_edit_subtitle \(state.summary.name)")
                .font(.subheadline)
                .foregroundStyle(Color.groupedMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func announce(_ message: String?) {
        if let message {
            AccessibilityNotification.Announcement(message).post()
        }
    }

    // MARK: The name

    private var nameCard: some View {
        card("contact_edit_name_section") {
            field(.prefix, label: "contact_edit_prefix", optional: true, placeholder: "contact_edit_prefix_placeholder")
            field(.firstName, label: "contact_edit_first_name")
            field(.middleName, label: "contact_edit_middle_name", optional: true)
            field(.lastName, label: "contact_edit_last_name")
            field(.suffix, label: "contact_edit_suffix", optional: true, placeholder: "contact_edit_suffix_placeholder")
            nameOrderPicker
            field(.nickname, label: "contact_edit_nickname", optional: true, help: "contact_edit_nickname_help")
            field(.maidenName, label: "contact_edit_maiden_name", optional: true)
            if let failure = state.failure(of: .saveName) {
                failureMessage(failure)
            }
            Button(action: onSaveName) {
                progressLabel("contact_edit_save_name", running: "contact_edit_saving", isRunning: state.running == .saveName)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!state.canSaveName)
        }
    }

    private func field(
        _ field: NameField,
        label: LocalizedStringResource,
        optional: Bool = false,
        placeholder: LocalizedStringResource? = nil,
        help: LocalizedStringResource? = nil
    ) -> some View {
        let error = state.fieldErrors[field]
        return VStack(alignment: .leading, spacing: 6) {
            fieldLabel(label, optional: optional)
            TextField(
                String(localized: label),
                text: Binding(get: { state.name[field] }, set: { onChange(field, $0) }),
                prompt: placeholder.map { Text($0).foregroundStyle(Color.groupedMuted) }
            )
            .monicaField(hasError: error != nil)
            .textInputAutocapitalization(.words)
            .autocorrectionDisabled()
            .textContentType(field.contentType)
            .submitLabel(.next)
            .focused($focus, equals: field)
            .onSubmit { focus = NameField.shownOrder.after(field) }
            .accessibilityLabel(Text(optional ? "\(String(localized: label)), \(String(localized: "contact_edit_optional"))" :
                    String(localized: label)))
            .accessibilityHint(Text(error ?? help.map { String(localized: $0) } ?? ""))
            .disabled(state.isRunning)
            if let help {
                Text(help)
                    .font(.footnote)
                    .foregroundStyle(Color.groupedMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // Read right after the field, also with hints switched off.
            if let error {
                ErrorText(message: error)
            }
        }
    }

    /// The label above a field, with "Optional" after it for a part that can stay empty. VoiceOver
    /// reads both on the field itself.
    private func fieldLabel(_ label: LocalizedStringResource, optional: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(label)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.ink)
            if optional {
                Text("contact_edit_optional")
                    .font(.footnote)
                    .foregroundStyle(Color.groupedMuted)
            }
        }
        .accessibilityHidden(true)
    }

    private var nameOrderPicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            fieldLabel("contact_edit_reads_as", optional: true)
            Picker(
                selection: Binding(get: { state.name.nameOrder }, set: { onChangeNameOrder($0) })
            ) {
                Text("contact_edit_follow_preference").tag(NameOrder?.none)
                Text("contact_edit_given_first").tag(NameOrder?.some(.givenFirst))
                Text("contact_edit_family_first").tag(NameOrder?.some(.familyFirst))
            } label: {
                Text("contact_edit_reads_as")
            }
            .pickerStyle(.menu)
            .tint(Color.ink)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .padding(.horizontal, 2)
            .disabled(state.isRunning)
            .accessibilityLabel(Text("contact_edit_optional_label \(String(localized: "contact_edit_reads_as"))"))
        }
    }

    // MARK: Deleting

    private var deleteCard: some View {
        card("contact_edit_delete_section") {
            Text(state.canDelete ? "contact_edit_delete_explanation" : "contact_edit_delete_me")
                .font(.subheadline)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let failure = state.failure(of: .delete) {
                failureMessage(failure)
            }
            Button(action: onAskDelete) {
                progressLabel("contact_edit_delete", running: "contact_edit_deleting", isRunning: state.running == .delete, symbol: "trash")
            }
            .buttonStyle(OutlinedButtonStyle())
            .disabled(!state.canDelete || state.isRunning)
            // Why it cannot be used is the text above, said again on the button.
            .accessibilityHint(state.canDelete ? Text(verbatim: "") : Text("contact_edit_delete_me"))
        }
        .alert(
            Text("contact_edit_delete_title \(state.summary.name)"),
            isPresented: Binding(get: { state.isConfirmingDelete }, set: {
                if !$0 {
                    onCancelDelete()
                }
            })
        ) {
            Button("contact_edit_delete", role: .destructive, action: onConfirmDelete)
            Button("contact_edit_cancel", role: .cancel, action: onCancelDelete)
        } message: {
            Text("contact_edit_delete_message")
        }
    }

    // MARK: Shared

    /// A section of the sheet, as the web's cards: a heading, then its content.
    private func card(_ title: LocalizedStringResource, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.groupedCard, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func progressLabel(
        _ title: LocalizedStringResource, running: LocalizedStringResource, isRunning: Bool, symbol: String? = nil
    ) -> some View {
        HStack(spacing: 8) {
            if isRunning {
                ProgressView()
                    .tint(Color.ink)
                Text(running)
            } else {
                if let symbol {
                    Image(systemName: symbol)
                        .accessibilityHidden(true)
                }
                Text(title)
            }
        }
    }

    /// Why a change of a section did not happen, under it, with Try again when sending it again can
    /// help.
    private func failureMessage(_ failure: EditFailure) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ErrorText(message: failureText(failure), withIcon: true)
            HStack(spacing: 8) {
                if failure.canTryAgain {
                    Button("contact_edit_try_again", action: onTryAgain)
                        .buttonStyle(TextButtonStyle())
                }
                Button("contact_edit_dismiss", action: onDismissFailure)
                    .buttonStyle(TextButtonStyle())
            }
            .padding(.leading, -12)
        }
    }
}

/// What a failure of the sheet says.
func failureText(_ failure: EditFailure) -> String {
    switch failure {
    case .offline: String(localized: "contact_edit_offline")
    case let .refused(message): message
    case .gone: String(localized: "contact_not_found")
    case let .other(error): String(localized: error.message)
    }
}

extension EditFailure {
    /// Whether sending the same change again can work.
    var canTryAgain: Bool {
        switch self {
        case .offline, .other: true
        case .refused, .gone: false
        }
    }
}

extension NameField {
    /// The parts in the order the sheet shows them.
    static let shownOrder: [NameField] = [.prefix, .firstName, .middleName, .lastName, .suffix, .nickname, .maidenName]

    /// What the keyboard can suggest for this part.
    var contentType: UITextContentType? {
        switch self {
        case .prefix: .namePrefix
        case .firstName: .givenName
        case .middleName: .middleName
        case .lastName: .familyName
        case .suffix: .nameSuffix
        case .nickname: .nickname
        case .maidenName: nil
        }
    }
}

private extension [NameField] {
    /// The field after `field`, nil after the last one.
    func after(_ field: NameField) -> NameField? {
        guard let index = firstIndex(of: field), index + 1 < count else { return nil }
        return self[index + 1]
    }
}
