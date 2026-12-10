// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import PhotosUI
import SwiftUI

// The stateless cards of the Profile page and the pieces they share with the deletion sheet.

/// A section of the page, as the web's cards: a heading, then its content.
struct ProfileCardView<Content: View>: View {
    let title: LocalizedStringResource
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.groupedCard, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// What a change did, under the part of the page it concerns.
struct ProfileNoticeView: View {
    let notice: ProfileNotice?
    let group: ProfileNotice.Group

    var body: some View {
        if let notice, notice.group == group {
            Label {
                Text(noticeText(notice))
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "checkmark.circle")
                    .accessibilityHidden(true)
            }
            .font(.subheadline)
            .foregroundStyle(Color.ink)
        }
    }
}

/// Why a change did not happen, with a button to put the message away.
struct ProfileFailureView: View {
    let failure: EditFailure?
    let onDismiss: () -> Void

    var body: some View {
        if let failure {
            VStack(alignment: .leading, spacing: 8) {
                ErrorText(message: failureText(failure), withIcon: true)
                Button("contact_edit_dismiss", action: onDismiss)
                    .buttonStyle(TextButtonStyle())
                    .padding(.leading, -12)
            }
        }
    }
}

/// The first card: the photo, the button to choose one and the one to remove it.
struct ProfilePhotoCardView: View {
    let profile: Profile
    let state: ProfileUiState
    let accountPhoto: Data?
    @Binding var pickedPhoto: PhotosPickerItem?
    let onAskRemovePhoto: () -> Void
    let onDismissFailure: () -> Void

    var body: some View {
        ProfileCardView(title: "profile_photo_section") {
            VStack(spacing: 12) {
                AccountPicture(initials: profile.initials, photo: state.photo ?? accountPhoto, size: 96)
                    // The subject of this card, unlike everywhere else the picture shows.
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(profile.hasPhoto ? "profile_your_photo" : "profile_no_photo"))
                    .accessibilityAddTraits(.isImage)
                if profile.uploadsAvailable {
                    PhotosPicker(selection: $pickedPhoto, matching: .images) {
                        ProgressLabelView(
                            title: "profile_choose_photo",
                            running: "profile_sending_photo",
                            isRunning: state.running == .uploadPhoto,
                            symbol: "photo"
                        )
                    }
                    .buttonStyle(OutlinedButtonStyle())
                    .disabled(!state.canChoosePhoto)
                }
                if profile.hasPhoto {
                    Button(action: onAskRemovePhoto) {
                        ProgressLabelView(
                            title: "profile_remove_photo",
                            running: "profile_removing_photo",
                            isRunning: state.running == .removePhoto
                        )
                    }
                    .buttonStyle(TextButtonStyle())
                    .disabled(!state.canRemovePhoto)
                }
            }
            .frame(maxWidth: .infinity)
            Text(profile.uploadsAvailable ? "profile_photo_help" : "profile_uploads_unavailable")
                .font(.footnote)
                .foregroundStyle(Color.groupedMuted)
                .fixedSize(horizontal: false, vertical: true)
            if let error = state.fieldErrors[.photo] {
                ErrorText(message: error)
            }
            ProfileNoticeView(notice: state.notice, group: .photo)
            ProfileFailureView(failure: state.failure(of: .uploadPhoto), onDismiss: onDismissFailure)
            ProfileFailureView(failure: state.failure(of: .removePhoto), onDismiss: onDismissFailure)
        }
    }
}

/// The last card: what deleting the account does, and the button that asks for it.
struct ProfileDeleteCardView: View {
    let hasPassword: Bool
    let canDelete: Bool
    let onAskDelete: () -> Void

    var body: some View {
        ProfileCardView(title: "profile_delete_section") {
            Text("profile_delete_explanation")
                .font(.subheadline)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            if hasPassword {
                Button(action: onAskDelete) {
                    Label("profile_delete_account", systemImage: "trash")
                }
                .buttonStyle(OutlinedButtonStyle())
                .disabled(!canDelete)
            } else {
                Text("profile_no_password")
                    .font(.footnote)
                    .foregroundStyle(Color.groupedMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// A button's label that becomes a spinner and the running text while its action runs.
struct ProgressLabelView: View {
    let title: LocalizedStringResource
    let running: LocalizedStringResource
    let isRunning: Bool
    var symbol: String?

    var body: some View {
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
}
