// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import PhotosUI
import SwiftUI

/// Connects `ProfileScreen` to its `ProfileViewModel`, and tells the account button what changed.
struct ProfileRoute: View {
    @State var viewModel: ProfileViewModel
    let account: AccountBadge
    let onAccount: () -> Void
    /// The name, address or photo changed: the account button and the menu show them again.
    let onChanged: () -> Void

    var body: some View {
        ProfileScreen(
            state: viewModel.state,
            account: account,
            onAccount: onAccount,
            onChange: { viewModel.change($0, to: $1) },
            onSaveName: { Task { await changed(viewModel.saveName()) } },
            onPickPhoto: { data in Task { await changed(viewModel.pickPhoto(data)) } },
            onPhotoPickFailed: { viewModel.photoPickFailed() },
            onAskRemovePhoto: { viewModel.askRemovePhoto() },
            onConfirmRemovePhoto: { Task { await changed(viewModel.confirmRemovePhoto()) } },
            onCancelRemovePhoto: { viewModel.cancelRemovePhoto() },
            onAskEmailChange: { viewModel.askEmailChange() },
            onConfirmPassword: { Task { await changed(viewModel.confirmPassword()) } },
            onCancelPassword: { viewModel.cancelPasswordPrompt() },
            onPasswordPromptClosed: { viewModel.passwordPromptClosed() },
            onAskDelete: { viewModel.askDelete() },
            onConfirmDelete: { Task { await viewModel.confirmDelete() } },
            onCancelDelete: { viewModel.cancelDelete() },
            onDismissFailure: { viewModel.dismissFailure() }
        )
        .task { await viewModel.load() }
    }

    private func changed(_ isChanged: Bool) {
        if isChanged {
            onChanged()
        }
    }
}

/// The Profile settings page: the photo, the names, the address and the deletion of the account, as
/// the web's profile page and the design's iOS screen. Stateless. See
/// `specs/017-settings-menu-profile/contracts/ui.md`.
struct ProfileScreen: View {
    let state: ProfileUiState
    let account: AccountBadge
    let onAccount: () -> Void
    let onChange: (ProfileField, String) -> Void
    let onSaveName: () -> Void
    let onPickPhoto: (Data) -> Void
    let onPhotoPickFailed: () -> Void
    let onAskRemovePhoto: () -> Void
    let onConfirmRemovePhoto: () -> Void
    let onCancelRemovePhoto: () -> Void
    let onAskEmailChange: () -> Void
    let onConfirmPassword: () -> Void
    let onCancelPassword: () -> Void
    let onPasswordPromptClosed: () -> Void
    let onAskDelete: () -> Void
    let onConfirmDelete: () -> Void
    let onCancelDelete: () -> Void
    let onDismissFailure: () -> Void

    @State private var pickedPhoto: PhotosPickerItem?
    @FocusState private var focus: ProfileField?
    @AccessibilityFocusState private var isTitleFocused: Bool
    @Environment(\.locale) private var locale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                StaleNoticeView(since: state.staleSince)
                if let profile = state.profile {
                    ProfilePhotoCardView(
                        profile: profile, state: state, accountPhoto: account.photo, pickedPhoto: $pickedPhoto,
                        onAskRemovePhoto: onAskRemovePhoto, onDismissFailure: onDismissFailure
                    )
                    detailsCard
                    emailCard(profile)
                    ProfileDeleteCardView(hasPassword: profile.hasPassword, canDelete: state.canDelete, onAskDelete: onAskDelete)
                } else if let error = state.loadError {
                    ErrorText(message: String(localized: error.message), withIcon: true)
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 200)
                        .accessibilityLabel(Text("profile_loading"))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.groupedPage)
        .safeAreaInset(edge: .top, spacing: 0) { topBar }
        .task {
            try? await Task.sleep(for: .milliseconds(300))
            isTitleFocused = true
        }
        .task(id: pickedPhoto) {
            guard let item = pickedPhoto else { return }
            defer { pickedPhoto = nil }
            if let data = try? await item.loadTransferable(type: Data.self) {
                onPickPhoto(data)
            } else {
                onPhotoPickFailed()
            }
        }
        .onChange(of: state.notice) {
            if let notice = state.notice {
                AccessibilityNotification.Announcement(noticeText(notice)).post()
            }
        }
        .onChange(of: state.fieldErrors) {
            if let field = [ProfileField.photo, .firstName, .lastName, .email].first(where: { state.fieldErrors[$0] != nil }),
               let message = state.fieldErrors[field]
            {
                if field != .photo {
                    focus = field
                }
                AccessibilityNotification.Announcement(message).post()
            }
        }
        .onChange(of: state.failed) { _, failed in
            if let failed {
                AccessibilityNotification.Announcement(failureText(failed.failure)).post()
            }
        }
        .onChange(of: state.staleSince == nil) {
            AccessibilityNotification.Announcement(staleAnnouncement(since: state.staleSince, now: .now, locale: locale)).post()
        }
        .alert(
            "profile_remove_photo_title",
            isPresented: Binding(get: { state.isConfirmingPhotoRemoval }, set: {
                if !$0 {
                    onCancelRemovePhoto()
                }
            })
        ) {
            Button("profile_remove_photo", role: .destructive, action: onConfirmRemovePhoto)
            Button("profile_cancel", role: .cancel, action: onCancelRemovePhoto)
        }
        .alert(
            "profile_password",
            isPresented: Binding(get: { state.isAskingPassword }, set: {
                if !$0 {
                    onPasswordPromptClosed()
                }
            })
        ) {
            SecureField(
                String(localized: "profile_password"),
                text: Binding(get: { state.password }, set: { onChange(.password, $0) })
            )
            .textContentType(.password)
            Button("profile_save_email", action: onConfirmPassword)
            Button("profile_cancel", role: .cancel, action: onCancelPassword)
        } message: {
            Text(state.fieldErrors[.password].map { "\($0)\n\(String(localized: "profile_password_help"))" }
                ?? String(localized: "profile_password_help"))
        }
        .sheet(isPresented: Binding(get: { state.isDeleting }, set: {
            if !$0 {
                onCancelDelete()
            }
        })) {
            DeleteAccountSheetView(
                state: state,
                onChangePassword: { onChange(.password, $0) },
                onConfirm: onConfirmDelete,
                onCancel: onCancelDelete
            )
        }
    }

    private var topBar: some View {
        HStack {
            AccountButton(account: account, action: onAccount)
            Spacer()
            Text("settings_profile")
                .font(.headline)
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isTitleFocused)
            Spacer()
            Color.clear.frame(width: 44, height: 44)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .background(Color.groupedPage.ignoresSafeArea(edges: .top))
    }

    // MARK: The names

    private var detailsCard: some View {
        ProfileCardView(title: "profile_details_section") {
            field(.firstName, label: "profile_first_name", contentType: .givenName)
            field(.lastName, label: "profile_last_name", contentType: .familyName)
            ProfileNoticeView(notice: state.notice, group: .name)
            ProfileFailureView(failure: state.failure(of: .saveName), onDismiss: onDismissFailure)
            Button(action: onSaveName) {
                ProgressLabelView(title: "profile_save_changes", running: "profile_saving", isRunning: state.running == .saveName)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!state.canSaveName)
        }
    }

    // MARK: The address

    private func emailCard(_ profile: Profile) -> some View {
        ProfileCardView(title: "profile_email_section") {
            if state.canChangeEmail {
                field(.email, label: "profile_email", contentType: .emailAddress, help: "profile_email_help")
                ProfileNoticeView(notice: state.notice, group: .email)
                ProfileFailureView(failure: state.failure(of: .changeEmail), onDismiss: onDismissFailure)
                Button(action: onAskEmailChange) {
                    ProgressLabelView(title: "profile_save_email", running: "profile_saving", isRunning: state.running == .changeEmail)
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!state.canSaveEmail)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text("profile_email")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.ink)
                    Text(verbatim: profile.email)
                        .font(.body)
                        .foregroundStyle(Color.ink)
                        .textSelection(.enabled)
                }
                .accessibilityElement(children: .combine)
                Text("profile_no_password")
                    .font(.footnote)
                    .foregroundStyle(Color.groupedMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Shared

    private func field(
        _ field: ProfileField, label: LocalizedStringResource, contentType: UITextContentType, help: LocalizedStringResource? = nil
    ) -> some View {
        let error = state.fieldErrors[field]
        let text = Binding(
            get: { field == .email ? state.email : field == .firstName ? state.firstName : state.lastName },
            set: { onChange(field, $0) }
        )
        return VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.ink)
                .accessibilityHidden(true)
            TextField(String(localized: label), text: text)
                .monicaField(hasError: error != nil)
                .textContentType(contentType)
                .textInputAutocapitalization(field == .email ? .never : .words)
                .keyboardType(field == .email ? .emailAddress : .default)
                .autocorrectionDisabled()
                .focused($focus, equals: field)
                .submitLabel(field == .firstName ? .next : .done)
                .onSubmit {
                    if field == .firstName {
                        focus = .lastName
                    }
                }
                .disabled(state.isRunning)
                .accessibilityLabel(Text(label))
                .accessibilityHint(Text(error ?? help.map { String(localized: $0) } ?? ""))
            if let help {
                Text(help)
                    .font(.footnote)
                    .foregroundStyle(Color.groupedMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let error {
                ErrorText(message: error)
            }
        }
    }
}
