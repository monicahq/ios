// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

// The vault tab bar, icons only, to check by eye in light, dark, French and at the largest text size.

#Preview("People selected") {
    VaultTabBarView(selection: .people) { _ in }
}

#Preview("Dark") {
    VaultTabBarView(selection: .knowledge) { _ in }
        .preferredColorScheme(.dark)
}

#Preview("French") {
    VaultTabBarView(selection: .dashboard) { _ in }
        .environment(\.locale, Locale(identifier: "fr"))
}

#Preview("Largest text") {
    VaultTabBarView(selection: .people) { _ in }
        .dynamicTypeSize(.accessibility5)
}
