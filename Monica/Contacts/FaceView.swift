// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// One contact's face: its photo in a circle, or its initials, or a person symbol when its name
/// gives none. Never read by VoiceOver: what it sits in says who it is (a vault card says how many
/// people the vault holds, a dashboard row names the person).
struct FaceView: View {
    let face: Face
    /// The photo's bytes, once loaded; bytes that are not an image show initials.
    let photo: Data?

    /// 32 pt at the default text size (40 pt on a People row), growing with it but kept so four
    /// faces fit a card.
    @ScaledMetric private var size: CGFloat

    /// The largest it grows to with the text size.
    private let maxSize: CGFloat

    init(face: Face, photo: Data?, size: CGFloat = 32, maxSize: CGFloat = 56) {
        self.face = face
        self.photo = photo
        self.maxSize = maxSize
        _size = ScaledMetric(wrappedValue: size, relativeTo: .subheadline)
    }

    var body: some View {
        let side = min(size, maxSize)
        Group {
            if let photo, let image = UIImage(data: photo) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .accessibilityIgnoresInvertColors()
            } else if let initials = personInitials(face.name) {
                Text(verbatim: initials)
                    .font(.system(size: side * 0.38, weight: .semibold))
                    .foregroundStyle(Color.ink)
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: side * 0.45))
                    .foregroundStyle(Color.ink)
            }
        }
        .frame(width: side, height: side)
        .background(Color.hairline)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(Color.faceOutline, lineWidth: 1))
        // A ring of the card's colour keeps overlapping faces apart.
        .padding(2)
        .background(Color.groupedCard, in: Circle())
        .accessibilityHidden(true)
    }
}
