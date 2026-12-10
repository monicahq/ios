// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// One entry of Activity, as the web's `_log-row`: who, the action's key, the sentence, when and from
/// where. Read as one element by VoiceOver, without the key. Stateless. See
/// `specs/019-account-logs/contracts/ui.md`.
struct LogRowView: View {
    let entry: LogEntry
    let now: Date

    /// The icon's tile grows with the text.
    @ScaledMetric(relativeTo: .body) private var iconSize = 28
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.body)
                .foregroundStyle(Color.ink)
                .frame(width: iconSize, height: iconSize)
                .background(Color.groupedPage, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        author
                        action
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        author
                        action
                    }
                }
                Text(verbatim: entry.description)
                    .font(.subheadline)
                    .foregroundStyle(Color.groupedMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Text(
                    verbatim: "\(LogsText.when(entry.createdAt, now: now, locale: locale)) · \(LogsText.address(of: entry, locale: locale))"
                )
                .font(entry.ipAddress == nil ? .caption : .caption.monospaced())
                .foregroundStyle(Color.groupedMuted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: LogsText.label(of: entry, locale: locale)))
    }

    private var author: some View {
        Text(verbatim: entry.author)
            .font(.body.weight(.semibold))
            .foregroundStyle(Color.ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var action: some View {
        Text(verbatim: entry.action)
            .font(.caption.monospaced())
            .foregroundStyle(Color.groupedMuted)
            .fixedSize(horizontal: false, vertical: true)
    }
}
