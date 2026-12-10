// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The vault's tabs, as they will be: Dashboard and People work; Things, Knowledge and adding
/// somebody are shown dimmed until they exist in the app. A plain row rather than a `TabView`, which
/// cannot show a tab that cannot be chosen (specs/007-contacts-list/research.md, R8). Stateless.
struct VaultTabBarView: View {
    let selection: VaultTab
    let onSelect: (VaultTab) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 0) {
                tab("dashboard_tab_dashboard", symbol: "house", tab: .dashboard)
                tab("dashboard_tab_people", symbol: "person.2", tab: .people)
                // Disabled until things and knowledge exist in the app.
                tab("dashboard_tab_things", symbol: "key", tab: nil)
                tab("dashboard_tab_knowledge", symbol: "book", tab: nil)
            }
            .padding(4)
            .frame(minHeight: 62)
            .floatingCapsule()
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isTabBar)
            .accessibilityLabel(Text("dashboard_tabs"))
            Button {} label: {
                Image(systemName: "plus")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.ink)
                    .frame(width: 62, height: 62)
                    .floatingCircle()
            }
            .buttonStyle(FloatingButtonStyle())
            // Disabled until adding somebody exists in the app.
            .disabled(true)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .accessibilityLabel(Text("dashboard_add_contact"))
            .accessibilityShowsLargeContentViewer {
                Label {
                    Text("dashboard_add_contact")
                } icon: {
                    Image(systemName: "plus")
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    /// One tab; `tab` is nil for a tab whose feature does not exist yet, shown disabled.
    private func tab(_ title: LocalizedStringResource, symbol: String, tab: VaultTab?) -> some View {
        let isSelected = tab != nil && tab == selection
        return Button {
            if let tab {
                onSelect(tab)
            }
        } label: {
            VStack(spacing: 2) {
                // The selected tab is told by its filled symbol and heavier label, not only by the
                // capsule, too faint to be seen alone (WCAG 1.4.11).
                Image(systemName: isSelected ? "\(symbol).fill" : symbol)
                    .font(.title3)
                if !dynamicTypeSize.isAccessibilitySize {
                    Text(title)
                        .font(.caption2.weight(isSelected ? .heavy : .regular))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .foregroundStyle(Color.ink)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(isSelected ? Color.hairline : .clear, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(FloatingButtonStyle())
        .disabled(tab == nil)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityShowsLargeContentViewer {
            Label {
                Text(title)
            } icon: {
                Image(systemName: symbol)
            }
        }
    }
}
