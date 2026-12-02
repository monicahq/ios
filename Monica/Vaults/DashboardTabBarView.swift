import SwiftUI

/// The vault's tabs, as they will be: only Dashboard works until People, Things and Knowledge exist
/// in the app, and adding a contact with them. A plain row rather than a `TabView`, which cannot show
/// a tab that cannot be chosen (specs/006-vault-dashboard/research.md, R9). Stateless.
struct DashboardTabBarView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 0) {
                tab("dashboard_tab_dashboard", symbol: "house", isSelected: true)
                tab("dashboard_tab_people", symbol: "person.2", isSelected: false)
                tab("dashboard_tab_things", symbol: "key", isSelected: false)
                tab("dashboard_tab_knowledge", symbol: "book", isSelected: false)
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
            // Disabled until adding a contact exists in the app.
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

    private func tab(_ title: LocalizedStringResource, symbol: String, isSelected: Bool) -> some View {
        Button {} label: {
            VStack(spacing: 2) {
                Image(systemName: symbol)
                    .font(.title3)
                if !dynamicTypeSize.isAccessibilitySize {
                    Text(title)
                        .font(.caption2.weight(.semibold))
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
        .disabled(!isSelected)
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
