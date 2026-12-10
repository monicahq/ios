// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The options of one Language and formats preference, with the web's examples and a checkmark on
/// the current one. Picking an option saves it, and the sheet closes. Stateless. See
/// `specs/018-account-preferences/contracts/ui.md`, Choice sheets.
struct PreferencesChoiceSheetView: View {
    let title: String
    let options: [PreferenceOption]
    let onChoose: (PreferencesChange) -> Void
    let onCancel: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        NavigationStack {
            List(options) { option in
                Button { onChoose(option.change) } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            label(of: option)
                                .font(.body)
                                .foregroundStyle(Color.ink)
                            if let detail = option.detail {
                                Text(verbatim: detail)
                                    .font(.footnote.monospaced())
                                    .foregroundStyle(Color.groupedMuted)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        if option.isSelected {
                            Image(systemName: "checkmark")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(Color.ink)
                                .accessibilityHidden(true)
                        }
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(option.isSelected ? [.isButton, .isSelected] : .isButton)
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("profile_cancel", action: onCancel)
                }
            }
        }
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.medium, .large])
    }

    /// The label, a language's own name read in its own language.
    private func label(of option: PreferenceOption) -> Text {
        var text = AttributedString(option.label)
        if let language = option.speechLanguage {
            text.languageIdentifier = language
        }
        return Text(text)
    }
}
