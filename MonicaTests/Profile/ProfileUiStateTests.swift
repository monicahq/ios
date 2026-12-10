// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

@testable import Monica
import Testing

struct ProfileUiStateTests {
    @Test func `each notice shows under its own part of the page`() {
        #expect(ProfileNotice.nameSaved.group == .name)
        #expect(ProfileNotice.photoSaved.group == .photo)
        #expect(ProfileNotice.photoRemoved.group == .photo)
        #expect(ProfileNotice.emailSent("a@example.com").group == .email)
    }

    @Test func `each notice says what was done`() {
        #expect(noticeText(.nameSaved) == String(localized: "profile_name_saved"))
        #expect(noticeText(.photoSaved) == String(localized: "profile_photo_saved"))
        #expect(noticeText(.photoRemoved) == String(localized: "profile_photo_removed"))
        #expect(noticeText(.emailSent("a@example.com")).contains("a@example.com"))
    }

    @Test func `nothing can be done before the profile is known`() {
        let state = ProfileUiState()

        #expect(!state.canSaveName)
        #expect(!state.canChangeEmail)
        #expect(!state.canSaveEmail)
        #expect(!state.canChoosePhoto)
        #expect(!state.canRemovePhoto)
        #expect(!state.canDelete)
        #expect(state.failure(of: .saveName) == nil)
    }
}
