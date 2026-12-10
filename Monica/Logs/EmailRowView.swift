// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// One email sent, as the web's `_email-sent-row`: the subject, who it went to, where it got to and
/// when it left. A button that opens it, read as one element. Stateless. See
/// `specs/019-account-logs/contracts/ui.md`.
struct EmailRowView: View {
    let email: EmailSent
    let now: Date
    let onOpen: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        Button(action: onOpen) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: LogsText.subject(of: email, locale: locale))
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.ink)
                    Text(verbatim: LogsText.recipient(of: email, locale: locale))
                        .font(.subheadline)
                        .foregroundStyle(Color.groupedMuted)
                    EmailStatusLine(status: email.status, sent: LogsText.sent(email, now: now, locale: locale))
                        .padding(.top, 2)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.groupedMuted)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 4)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: LogsText.label(of: email, locale: locale)))
    }
}

/// The status and when the email left, side by side, or stacked when they do not fit.
struct EmailStatusLine: View {
    let status: EmailDeliveryStatus
    let sent: String?

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { content }
            VStack(alignment: .leading, spacing: 4) { content }
        }
    }

    @ViewBuilder private var content: some View {
        EmailStatusView(status: status)
        if let sent {
            Text(verbatim: sent)
                .font(.caption)
                .foregroundStyle(Color.groupedMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Where an email got to: always its word, with a symbol that only repeats it. The symbol keeps the
/// ink colour: the web's tones would need colours of their own to meet contrast in light.
struct EmailStatusView: View {
    let status: EmailDeliveryStatus

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: status.symbol)
                .accessibilityHidden(true)
            Text(LocalizedStringKey(status.titleKey))
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(Color.ink)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        // A rounded rectangle rather than a capsule, so a word that wraps keeps its border clear.
        .background(Color.groupedPage, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.hairline, lineWidth: 1))
    }
}
