// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// Says `message` to VoiceOver once a sheet has closed or a page has gone: said at the same moment,
/// VoiceOver drops it when it moves to the screen shown.
@MainActor
func announceAfterTransition(_ message: String) {
    Task {
        try? await Task.sleep(for: .milliseconds(600))
        var announcement = AttributedString(message)
        announcement.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(announcement).post()
    }
}
