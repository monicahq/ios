// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

extension EnvironmentValues {
    /// Counts the times the settings menu closed on the page it opened from, so the account button
    /// takes VoiceOver focus back.
    @Entry var accountMenuClosings = 0
}

/// Who the account button shows: the signed-in person's name and, once loaded, their photo.
struct AccountBadge: Equatable {
    var name: String
    /// The 96 pixel photo; bytes that are not an image show the initials.
    var photo: Data?

    var initials: String? {
        personInitials(name)
    }
}

/// The round button at the top left of the signed-in screens: the person's photo, or their initials,
/// or a person symbol when their name gives none. It opens the settings menu. Stateless.
struct AccountButton: View {
    let account: AccountBadge
    let action: () -> Void

    @Environment(\.accountMenuClosings) private var menuClosings
    @AccessibilityFocusState private var isFocused: Bool

    var body: some View {
        Button(action: action) {
            AccountPicture(initials: account.initials, photo: account.photo, size: 36)
                .frame(width: 44, height: 44)
                .floatingCircle()
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("account_button"))
        .accessibilityValue(Text(account.name))
        .accessibilityHint(Text("account_button_hint"))
        .accessibilityFocused($isFocused)
        // The menu closed without opening another page: VoiceOver comes back where it started.
        .onChange(of: menuClosings) { isFocused = true }
        .accessibilityShowsLargeContentViewer {
            Label {
                Text("account_button")
            } icon: {
                Image(systemName: "person.crop.circle")
            }
        }
    }
}

/// The person's photo in a circle, or their initials, or a person symbol. Decorative: what holds it
/// says whose it is.
struct AccountPicture: View {
    let initials: String?
    let photo: Data?
    let size: CGFloat

    var body: some View {
        Group {
            if let photo, let image = UIImage(data: photo) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .accessibilityIgnoresInvertColors()
            } else if let initials, size <= 44 {
                // Capped as the system caps bar buttons: the Large Content Viewer shows it big.
                Text(verbatim: initials)
                    .font(.subheadline.weight(.semibold))
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                    .foregroundStyle(Color.ink)
            } else if let initials {
                Text(verbatim: initials)
                    .font(.system(size: size * 0.38, weight: .semibold))
                    .foregroundStyle(Color.ink)
            } else {
                Image(systemName: "person.fill")
                    .font(size <= 44 ? .body : .system(size: size * 0.45))
                    .foregroundStyle(Color.ink)
            }
        }
        .frame(width: size, height: size)
        .background(Color.hairline)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

#Preview("Initials, photo, symbol") {
    HStack {
        AccountButton(account: AccountBadge(name: "Michael Scott")) {}
        AccountButton(account: AccountBadge(name: "")) {}
        AccountPicture(initials: "MS", photo: nil, size: 96)
    }
    .padding()
    .background(Color.groupedPage)
}
