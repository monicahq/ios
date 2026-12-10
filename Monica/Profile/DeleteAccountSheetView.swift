// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The confirmation before the account is deleted, as the design's iOS sheet: the warning, the
/// password, "Delete my account" and "Cancel". It cannot be swiped away while the deletion runs.
/// Stateless. See `specs/017-settings-menu-profile/contracts/ui.md`.
struct DeleteAccountSheetView: View {
    let state: ProfileUiState
    let onChangePassword: (String) -> Void
    let onConfirm: () -> Void
    let onCancel: () -> Void

    @FocusState private var isPasswordFocused: Bool
    @AccessibilityFocusState private var isTitleFocused: Bool

    private var isDeleting: Bool {
        state.running == .deleteAccount
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("profile_delete_title")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($isTitleFocused)
                    .fixedSize(horizontal: false, vertical: true)
                Text("profile_delete_warning")
                    .font(.body)
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if state.profile?.hasSubscription == true {
                    Text("profile_delete_subscription")
                        .font(.subheadline)
                        .foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                passwordField
                if let failure = state.failure(of: .deleteAccount) {
                    ErrorText(message: failureText(failure), withIcon: true)
                }
                VStack(spacing: 8) {
                    Button(role: .destructive, action: onConfirm) {
                        HStack(spacing: 8) {
                            if isDeleting {
                                ProgressView()
                                    .tint(Color.ink)
                                Text("profile_deleting")
                            } else {
                                Text("profile_delete_confirm")
                            }
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!state.canConfirmPassword || !state.canDelete && !isDeleting)
                    Button("profile_cancel", action: onCancel)
                        .buttonStyle(OutlinedButtonStyle())
                        .disabled(isDeleting)
                }
                .padding(.top, 8)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color.groupedCard)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(isDeleting)
        .accessibilityAction(.escape) {
            if !isDeleting {
                onCancel()
            }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(300))
            isTitleFocused = true
        }
        .onChange(of: state.fieldErrors[.password]) { _, error in
            if let error {
                isPasswordFocused = true
                AccessibilityNotification.Announcement(error).post()
            }
        }
        .onChange(of: state.failed) { _, failed in
            if let failed {
                AccessibilityNotification.Announcement(failureText(failed.failure)).post()
            }
        }
    }

    private var passwordField: some View {
        let error = state.fieldErrors[.password]
        return VStack(alignment: .leading, spacing: 6) {
            Text("profile_password")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.ink)
                .accessibilityHidden(true)
            SecureField(String(localized: "profile_password"), text: Binding(get: { state.password }, set: { onChangePassword($0) }))
                .monicaField(hasError: error != nil)
                .textContentType(.password)
                .focused($isPasswordFocused)
                .submitLabel(.done)
                .disabled(isDeleting)
                .accessibilityLabel(Text("profile_password"))
                .accessibilityHint(Text(error ?? String(localized: "profile_password_help")))
            Text("profile_password_help")
                .font(.footnote)
                .foregroundStyle(Color.groupedMuted)
                .fixedSize(horizontal: false, vertical: true)
            if let error {
                ErrorText(message: error)
            }
        }
    }
}
