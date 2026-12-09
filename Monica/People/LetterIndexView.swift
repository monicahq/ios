// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The column of letters on the right edge of the People list: tapping or sliding over a letter
/// picks it; for VoiceOver it is one adjustable element ("Index, B"), swiped up and down letter by
/// letter. Hidden at accessibility text sizes, where search and scrolling remain. See
/// `specs/007-contacts-list/research.md`, R10.
struct LetterIndexView: View {
    let letters: [String]
    /// The letter after and before a letter (the first when none), from the screen's state.
    let next: (String?) -> String?
    let previous: (String?) -> String?
    let onPick: (String) -> Void

    /// The letter last picked, which VoiceOver reads as the index's value.
    @State private var current: String?
    @ScaledMetric(relativeTo: .caption2) private var letterHeight: CGFloat = 15

    var body: some View {
        VStack(spacing: 0) {
            ForEach(letters, id: \.self) { letter in
                Text(verbatim: letter)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.ink)
                    .frame(width: 44, height: letterHeight)
            }
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { pick(at: $0.location.y - 6) }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("people_index"))
        .accessibilityValue(Text(verbatim: current ?? letters.first ?? ""))
        .accessibilityAdjustableAction { direction in
            // Steps from the letter VoiceOver reads, the first before any is picked.
            let shown = current ?? letters.first
            let letter = switch direction {
            case .increment: next(shown)
            case .decrement: previous(shown)
            @unknown default: current
            }
            if let letter {
                choose(letter)
            }
        }
        // A new filter or search brings new letters: the one picked may be gone.
        .onChange(of: letters) { current = nil }
        // Larger letters would run under the bars: search and scrolling do the same job.
        .dynamicTypeSize(...DynamicTypeSize.large)
    }

    /// The letter under a finger at `offset` from the first letter's top.
    private func pick(at offset: CGFloat) {
        guard !letters.isEmpty else { return }
        let index = min(max(Int(offset / letterHeight), 0), letters.count - 1)
        if letters[index] != current {
            choose(letters[index])
        }
    }

    private func choose(_ letter: String) {
        current = letter
        onPick(letter)
    }
}
