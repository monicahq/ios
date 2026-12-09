// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The countries the instance offers, its favourites first, searchable by name. Pushed in the
/// sheet; asks the countries the first time it opens. Stateless but for the words searched.
struct CountryListView: View {
    let countries: SectionEditUiState.CountryList
    let selected: String
    let onLoad: () -> Void
    let onPick: (Country?) -> Void

    @State private var query = ""
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    var body: some View {
        List {
            switch countries {
            case .notAsked, .loading:
                ProgressView()
                    .frame(maxWidth: .infinity)
            case let .failed(failure):
                VStack(alignment: .leading, spacing: 8) {
                    ErrorText(
                        message: failure == .offline ? localizedText("section_edit_countries_failed", locale: locale) :
                            failureText(failure),
                        withIcon: true
                    )
                    Button(action: onLoad) { TappableText("section_edit_try_again") }
                        .buttonStyle(.borderless)
                }
            case let .loaded(countries):
                let shown = countries.filter { query.isEmpty || $0.name.localizedStandardContains(query) }
                if query.isEmpty {
                    row(nil)
                }
                let favourites = shown.filter(\.isFavourite)
                if !favourites.isEmpty {
                    Section("section_edit_favourites") {
                        ForEach(favourites) { row($0) }
                    }
                }
                Section("section_edit_all_countries") {
                    ForEach(shown.filter { !$0.isFavourite }) { row($0) }
                }
            }
        }
        .searchable(text: $query, prompt: Text("section_edit_search"))
        .navigationTitle(Text("section_edit_country"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: onLoad)
    }

    private func row(_ country: Country?) -> some View {
        let isSelected = (country?.code ?? "") == selected
        return Button {
            onPick(country)
            dismiss()
        } label: {
            HStack {
                Text(verbatim: country?.name ?? localizedText("section_edit_none", locale: locale))
                    .foregroundStyle(Color.ink)
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.action)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
