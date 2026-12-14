// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The sheet the vault switcher opens: every vault of the account, the current one checked, then
/// "All vaults". It spans the screen's width, so names wrap instead of being cut. Choosing closes it.
/// Stateless. See `specs/010-vault-switcher-full-width/contracts/ui.md`.
struct VaultSwitcherSheetView: View {
    let rows: [VaultSwitcherRow]
    let onChoose: (String) -> Void
    let onAllVaults: () -> Void
    let onClose: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(rows) { row in
                        Button { onChoose(row.id) } label: { vaultRow(row) }
                            .buttonStyle(.plain)
                            .accessibilityElement(children: .combine)
                            .accessibilityAddTraits(row.isCurrent ? [.isButton, .isSelected] : .isButton)
                    }
                }
                Section {
                    Button(action: onAllVaults) {
                        Label {
                            Text("dashboard_all_vaults")
                                .font(.body)
                                .foregroundStyle(Color.ink)
                        } icon: {
                            Image(systemName: "archivebox")
                                .foregroundStyle(Color.groupedMuted)
                        }
                        .frame(minHeight: 44)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .navigationTitle(Text("vault_switcher_title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("vault_switcher_close", action: onClose)
                }
            }
        }
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.medium, .large])
        .accessibilityAction(.escape, onClose)
    }

    private func vaultRow(_ row: VaultSwitcherRow) -> some View {
        HStack(spacing: 12) {
            VaultSquare(vault: row.vault, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(row.vault.name)
                    .font(.body)
                    .foregroundStyle(Color.ink)
                Text(row.subtitle)
                    .font(.footnote)
                    .foregroundStyle(Color.groupedMuted)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if row.isCurrent {
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.ink)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}
