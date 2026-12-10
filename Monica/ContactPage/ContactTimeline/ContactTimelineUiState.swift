// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// A contact's whole timeline, as its screen shows it. See
/// `specs/015-contact-timeline/data-model.md`, "Screen state".
struct ContactTimelineUiState: Equatable {
    /// The contact's name, from the copy of their page; nil when none was kept.
    var name: String?
    /// `loading`, `loaded`, `failed` or `notFound`; never `unavailable`.
    var timeline: PartState<WholeTimeline> = .loading
    var more: MoreState = .idle
    /// How many rows the last page added, until VoiceOver has been told.
    var arrived: Int?
    /// The first of them, which takes VoiceOver's focus.
    var arrivedFirstID: String?

    /// What ends the list.
    var footer: TimelineFooter {
        guard timeline.value?.next != nil else { return .none }
        if case let .failed(error) = more {
            return .failed(error)
        }
        return .loading
    }
}

/// The page after the rows shown.
enum MoreState: Equatable {
    case idle
    case loading
    /// It could not be loaded: the rows stay, and the footer offers to try again.
    case failed(AuthError)
}

/// The end of the list.
enum TimelineFooter: Equatable {
    /// Everything is loaded, or nothing yet.
    case none
    /// More exist: a progress indicator, which asks the next page when it shows.
    case loading
    /// The next page failed: why, and "Try again".
    case failed(AuthError)
}
