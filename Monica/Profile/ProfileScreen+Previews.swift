// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

// The Profile page's states, as `ProfileViewModel` produces them, to check by eye in light, dark and
// at the largest text size.

private enum Sample {
    static let profile = Profile(
        firstName: "Phoebe",
        lastName: "Buffay",
        email: "phoebe@example.com",
        emailVerified: true,
        nameOrder: nil,
        hasPhoto: false,
        hasPassword: true,
        uploadsAvailable: true,
        hasSubscription: true,
        photoAddress: nil,
        updatedAt: Date(timeIntervalSince1970: 1_796_212_800)
    )
    static let account = AccountBadge(name: "Phoebe Buffay", photo: nil)

    /// A picture standing for the person's photo.
    static var photo: Data? {
        UIImage(systemName: "person.crop.square.fill")?
            .withTintColor(.systemPurple, renderingMode: .alwaysOriginal)
            .pngData()
    }

    static func state(_ change: (inout ProfileUiState) -> Void = { _ in }) -> ProfileUiState {
        var state = ProfileUiState(profile: profile)
        change(&state)
        return state
    }
}

@MainActor
private func screen(_ state: ProfileUiState) -> some View {
    ProfileScreen(
        state: state,
        account: Sample.account,
        onAccount: {},
        onChange: { _, _ in },
        onSaveName: {},
        onPickPhoto: { _ in },
        onPhotoPickFailed: {},
        onAskRemovePhoto: {},
        onConfirmRemovePhoto: {},
        onCancelRemovePhoto: {},
        onAskEmailChange: {},
        onConfirmPassword: {},
        onCancelPassword: {},
        onPasswordPromptClosed: {},
        onAskDelete: {},
        onConfirmDelete: {},
        onCancelDelete: {},
        onDismissFailure: {}
    )
}

#Preview("Loaded") {
    screen(Sample.state())
}

#Preview("Loaded, dark") {
    screen(Sample.state())
        .preferredColorScheme(.dark)
}

#Preview("Loaded, largest text") {
    screen(Sample.state())
        .dynamicTypeSize(.accessibility5)
}

#Preview("Loading") {
    screen(ProfileUiState())
}

#Preview("Saving the names") {
    screen(Sample.state {
        $0.firstName = "Princess Consuela"
        $0.running = .saveName
    })
}

#Preview("Name refused, dark") {
    screen(Sample.state {
        $0.firstName = ""
        $0.fieldErrors[.firstName] = String(localized: "profile_name_required")
    })
    .preferredColorScheme(.dark)
}

#Preview("Address refused") {
    screen(Sample.state {
        $0.email = "phoebe@example"
        $0.failed = .init(action: .changeEmail, failure: .refused("The email must be a valid email address."))
    })
}

#Preview("Address sent") {
    screen(Sample.state {
        $0.profile?.emailVerified = false
        $0.notice = .emailSent("phoebe@example.com")
    })
}

#Preview("With a photo") {
    screen(Sample.state {
        $0.profile?.hasPhoto = true
        $0.photo = Sample.photo
        $0.notice = .photoSaved
    })
}

#Preview("With a photo, dark") {
    screen(Sample.state {
        $0.profile?.hasPhoto = true
        $0.photo = Sample.photo
    })
    .preferredColorScheme(.dark)
}

#Preview("Uploads unavailable") {
    screen(Sample.state { $0.profile?.uploadsAvailable = false })
}

#Preview("No password") {
    screen(Sample.state { $0.profile?.hasPassword = false })
}

#Preview("Offline, dark") {
    screen(Sample.state { $0.staleSince = Date(timeIntervalSince1970: 1_796_212_800) })
        .preferredColorScheme(.dark)
}

#Preview("Delete the account") {
    screen(Sample.state {
        $0.isDeleting = true
        $0.password = "secret"
    })
}

#Preview("Deletion refused, dark") {
    screen(Sample.state {
        $0.isDeleting = true
        $0.fieldErrors[.password] = "This is not the right password."
    })
    .preferredColorScheme(.dark)
}
