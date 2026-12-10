// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// Image fields following each other: square thumbnails, three to a row (one per line at the
/// accessibility text sizes, so captions never break inside a word), each with its caption. A
/// thumbnail not loaded shows a photo symbol; each opens the images full screen.
struct ImagesRowView: View {
    let fields: [TemplateField]
    let images: [URL: Data]
    let onOpen: (URL) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(fields) { field in
                    thumbnail(field)
                        .frame(maxWidth: 280)
                }
            }
        } else {
            HStack(alignment: .top, spacing: 6) {
                ForEach(fields) { field in
                    thumbnail(field)
                }
                // Keeps each thumbnail a third of the row.
                ForEach(0 ..< max(3 - fields.count, 0), id: \.self) { _ in
                    Color.clear.frame(maxWidth: .infinity, maxHeight: 0)
                        .accessibilityHidden(true)
                }
            }
        }
    }

    @ViewBuilder
    private func thumbnail(_ field: TemplateField) -> some View {
        if case let .image(file) = field.display, let address = file.content {
            Button { onOpen(address) } label: {
                VStack(alignment: .leading, spacing: 4) {
                    square(images[address])
                    Text(verbatim: field.label)
                        .font(.footnote)
                        .foregroundStyle(Color.groupedMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: field.label))
            .accessibilityHint(Text("contact_hint_open_photo"))
            .accessibilityAddTraits(.isButton)
        } else if case let .image(file) = field.display {
            // An older instance gives no address: the name only, under the field's label.
            LabelAbove(label: field.label) {
                Text(verbatim: file.name)
                    .foregroundStyle(Color.ink)
            }
        }
    }

    private func square(_ data: Data?) -> some View {
        Color.groupedPage
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let data, let image = UIImage(data: data) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .accessibilityIgnoresInvertColors()
                } else {
                    Image(systemName: "photo")
                        .font(.title3)
                        .foregroundStyle(Color.groupedMuted)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
