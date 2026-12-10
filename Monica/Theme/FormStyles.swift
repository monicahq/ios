// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

// What the forms of the app share: their fields and the messages under them.

extension View {
    /// A field drawn in the design system's colours, outlined at 3:1 so it reads as a control, and
    /// thicker when the instance refused it (not colour alone).
    func monicaField(hasError: Bool) -> some View {
        font(.body)
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(minHeight: 48)
            .background(Color.groupedPage, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(hasError ? Color.ink : Color.muted, lineWidth: hasError ? 2 : 1)
            )
    }
}

/// A message under a field, or above the button, in the instance's or the app's words.
struct ErrorText: View {
    let message: String
    var withIcon = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "exclamationmark.circle")
                .accessibilityHidden(true)
            Text(message)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(withIcon ? .subheadline : .footnote)
        .foregroundStyle(Color.ink)
    }
}
