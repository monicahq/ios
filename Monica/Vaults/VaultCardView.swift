// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import UIKit

/// One vault, as a card: one button, read as `VaultCard.spokenLabel`. Draws what `VaultCard`
/// decided; the photos are those the list loaded so far, by address.
struct VaultCardView: View {
    let vault: Vault
    let card: VaultCard
    let avatars: [URL: Data]
    let isAccessibilitySize: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 14) {
                header
                if !card.showsContactsLine {
                    faces
                }
                if let dates = card.datesThisMonth {
                    footer(dates)
                }
            }
            .padding(18)
            .background(Color.groupedCard, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: card.spokenLabel))
    }

    private var header: some View {
        // With the accessibility text sizes the square goes above the text, so the name keeps the
        // card's whole width.
        let layout = isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return layout {
            VaultSquare(vault: vault)
            VStack(alignment: .leading, spacing: 4) {
                Text(vault.name)
                    .font(.headline)
                    .foregroundStyle(Color.ink)
                if card.showsContactsLine {
                    Text("vault_contacts \(vault.contactCount)")
                        .font(.subheadline)
                        .foregroundStyle(Color.groupedMuted)
                }
                if let openedLine = card.openedLine {
                    Text(verbatim: openedLine)
                        .font(.subheadline)
                        .foregroundStyle(Color.groupedMuted)
                }
                if vault.isDefault, isAccessibilitySize {
                    DefaultBadge()
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if vault.isDefault, !isAccessibilitySize {
                DefaultBadge()
            }
        }
    }

    /// Up to four faces and "and N more", or "Nobody in it yet". At the accessibility text sizes the
    /// words go under the faces, so neither is squeezed.
    private var faces: some View {
        let layout = isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            if card.isNobodyYet {
                Text("vault_nobody_yet")
            } else {
                HStack(spacing: -6) {
                    ForEach(card.faces, id: \.id) { face in
                        FaceView(face: face, photo: face.avatarURL.flatMap { avatars[$0] })
                    }
                }
                if let more = card.moreFaces {
                    Text("vault_more_faces \(more)")
                }
            }
        }
        .font(.subheadline)
        .foregroundStyle(Color.groupedMuted)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func footer(_ dates: Int) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Rectangle()
                .fill(Color.hairline)
                .frame(height: 1)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(dates, format: .number)
                    .font(.title2.bold())
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text("vault_dates_this_month")
                    .font(.subheadline)
                    .foregroundStyle(Color.groupedMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// The badge of the vault records land in when nothing says which.
struct DefaultBadge: View {
    var body: some View {
        Text("vault_default")
            .font(.footnote.weight(.medium))
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 10)
            .frame(minHeight: 24)
            .background(Color.hairline, in: Capsule())
    }
}
