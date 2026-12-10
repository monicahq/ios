// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The images of a page, full screen on black: a close button, the caption and "2 of 3" above the
/// image; swipe sideways for the others, down to close. The button and the escape gesture close it
/// too, so no gesture is needed. Stateless. See `specs/010-contact-page-fields/contracts/ui.md`.
struct ImageGalleryView: View {
    let gallery: Gallery
    let images: [URL: Data]
    let onShow: (Int) -> Void
    let onClose: () -> Void

    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragDown: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            topBar
            TabView(selection: Binding(get: { gallery.index }, set: { onShow($0) })) {
                ForEach(Array(gallery.images.enumerated()), id: \.element.id) { index, image in
                    picture(image)
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .offset(y: reduceMotion ? 0 : max(dragDown, 0))
            .gesture(
                DragGesture(minimumDistance: 20)
                    .onChanged { value in
                        if abs(value.translation.height) > abs(value.translation.width) {
                            dragDown = value.translation.height
                        }
                    }
                    .onEnded { value in
                        if value.translation.height > 120 {
                            onClose()
                        }
                        dragDown = 0
                    }
            )
        }
        .background(Color.black.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .accessibilityAction(.escape, onClose)
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.14), in: Circle())
            }
            .accessibilityLabel(Text("contact_close"))
            VStack(spacing: 0) {
                Text(verbatim: gallery.current?.caption ?? "")
                    .font(.headline)
                    .foregroundStyle(.white)
                Text(verbatim: counter)
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.7))
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            Color.clear.frame(width: 44, height: 44)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
    }

    private var counter: String {
        String(format: localizedText("contact_gallery_counter", locale: locale), locale: locale, gallery.index + 1, gallery.images.count)
    }

    @ViewBuilder
    private func picture(_ image: PageImage) -> some View {
        if let data = images[image.address], let picture = UIImage(data: data) {
            Image(uiImage: picture)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIgnoresInvertColors()
                .accessibilityLabel(Text(verbatim: image.caption))
        } else {
            // Not loaded yet, or not reachable: the same photo symbol as the thumbnail.
            Image(systemName: "photo")
                .font(.largeTitle)
                .foregroundStyle(.white.opacity(0.8))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityLabel(Text(verbatim: image.caption))
        }
    }
}
