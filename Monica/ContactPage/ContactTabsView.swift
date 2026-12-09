// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The tabs of the page as pills scrolling sideways: Overview, the contact's template pages and
/// Relationships, each with its count. The selected one stays in sight. Stateless.
struct ContactTabsView: View {
    let tabs: [TabItem]
    let selection: ContactTab
    let onSelect: (ContactTab) -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(tabs) { item in
                        pill(item)
                            .id(item.tab)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 2)
            }
            .onChange(of: selection) { _, tab in
                proxy.scrollTo(tab, anchor: .center)
            }
            .onAppear { proxy.scrollTo(selection, anchor: .center) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
        .padding(.horizontal, -16)
    }

    private func pill(_ item: TabItem) -> some View {
        let isSelected = item.tab == selection
        return Button {
            onSelect(item.tab)
        } label: {
            HStack(spacing: 6) {
                Text(verbatim: title(item))
                    .font(.subheadline.weight(.semibold))
                if let count = item.count {
                    Text(count, format: .number)
                        .font(.subheadline)
                        .opacity(0.75)
                }
            }
            .foregroundStyle(isSelected ? Color.page : Color.ink)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .background(isSelected ? Color.ink : Color.groupedCard, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: spokenTitle(item)))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func title(_ item: TabItem) -> String {
        switch item.tab {
        case .overview: localizedText("contact_tab_overview", locale: locale)
        case .relationships: localizedText("contact_tab_relationships", locale: locale)
        case .page: item.label ?? ""
        }
    }

    /// "General, 4 fields filled", "Relationships, 14 relationships".
    private func spokenTitle(_ item: TabItem) -> String {
        guard let count = item.count else { return title(item) }
        let counted = switch item.tab {
        case .relationships:
            String(localized: "contact_relationship_count \(count)", bundle: localizedBundle(for: locale), locale: locale)
        default:
            String(localized: "contact_filled_fields \(count)", bundle: localizedBundle(for: locale), locale: locale)
        }
        return String(format: localizedText("contact_tab_with_count", locale: locale), locale: locale, title(item), counted)
    }
}
