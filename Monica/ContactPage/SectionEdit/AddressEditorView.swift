// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// An address part by part, with its label when the field offers labels, and a Country row pushing
/// the list of countries. Stateless.
struct AddressEditorView: View {
    let field: TemplateField
    let address: AddressDraft
    let countries: SectionEditUiState.CountryList
    let path: FieldPath
    var focus: AccessibilityFocusState<FieldPath?>.Binding
    let hint: Text
    let onChange: (AddressDraft) -> Void
    let onLoadCountries: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        if let items = field.offer?.items, !items.isEmpty {
            Picker(selection: Binding(get: { address.label.labelID }, set: { id in
                var address = address
                address.label = LabelChoice(labelID: id, wording: "")
                onChange(address)
            })) {
                Text("section_edit_none").tag(Int?.none)
                ForEach(items.filter { $0.isActive || $0.id == address.label.labelID }, id: \.id) { item in
                    Text(verbatim: item.label).tag(Int?.some(item.id))
                }
            } label: {
                Text("section_edit_label_picker")
            }
            .pickerStyle(.menu)
            if items.first(where: { $0.id == address.label.labelID })?.takesWording == true {
                part("section_edit_label_wording", \.label.wording, contentType: nil)
            }
        }
        part("section_edit_street", \.street, contentType: .streetAddressLine1)
            .accessibilityFocused(focus, equals: path)
        part("section_edit_extended", \.extended, contentType: .streetAddressLine2)
        part("section_edit_po_box", \.poBox, contentType: nil)
        part("section_edit_city", \.city, contentType: .addressCity)
        part("section_edit_region", \.region, contentType: .addressState)
        part("section_edit_postal_code", \.postalCode, contentType: .postalCode)
        NavigationLink {
            CountryListView(
                countries: countries,
                selected: address.country,
                onLoad: onLoadCountries,
                onPick: { country in
                    var address = address
                    address.country = country?.code ?? ""
                    address.countryName = country?.name ?? ""
                    onChange(address)
                }
            )
        } label: {
            LabeledContent {
                Text(verbatim: countryName)
            } label: {
                Text("section_edit_country")
            }
        }
    }

    /// The country chosen, by the name the instance gives, or the code while the list is not loaded.
    private var countryName: String {
        guard !address.country.isEmpty else { return localizedText("section_edit_none", locale: locale) }
        if !address.countryName.isEmpty {
            return address.countryName
        }
        if case let .loaded(countries) = countries, let country = countries.first(where: { $0.code == address.country }) {
            return country.name
        }
        return locale.localizedString(forRegionCode: address.country) ?? address.country
    }

    private func part(_ key: String, _ keyPath: WritableKeyPath<AddressDraft, String>, contentType: UITextContentType?) -> some View {
        let name = localizedText(key, locale: locale)
        return TextField(name, text: Binding(get: { address[keyPath: keyPath] }, set: { text in
            var address = address
            address[keyPath: keyPath] = text
            onChange(address)
        }))
        .textContentType(contentType)
        .accessibilityLabel(Text(verbatim: "\(field.label), \(name)"))
        .accessibilityHint(hint)
    }
}
