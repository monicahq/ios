// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// A template page of the contact: each section as its blocks (titled cards of fields, help texts,
/// dividers), each field drawn as its type asks. A page with no field shows the design's empty state.
/// Stateless. See `specs/010-contact-page-fields/contracts/ui.md`.
struct TemplatePageView: View {
    let page: TemplatePage
    let contactName: String
    let context: FieldContext
    /// The pencil of a section: opens its editor; nil while the page cannot be edited.
    var onEditSection: ((TemplateSection) -> Void)?

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if page.sections.allSatisfy(\.blocks.isEmpty) {
                emptyPage
            }
            ForEach(page.sections) { section in
                sectionView(section)
            }
        }
    }

    /// A section's blocks, the first titled with the section's title and its pencil. A section with
    /// no title of its own still shows its pencil, alone above its blocks.
    @ViewBuilder
    private func sectionView(_ section: TemplateSection) -> some View {
        let blocks = section.blocks
        let onEdit = onEditSection.flatMap { onEdit in section.isEditable ? { onEdit(section) } : nil }
        if let onEdit, section.title.isEmpty, !blocks.isEmpty {
            HStack {
                Spacer(minLength: 0)
                pencil(sectionTitle(section.title, locale: locale), onEdit: onEdit)
            }
        }
        ForEach(Array(blocks.enumerated()), id: \.element.id) { index, block in
            switch block {
            case let .card(_, title, fields):
                card(title: title, fields: fields, onEdit: index == 0 && !section.title.isEmpty ? onEdit : nil)
            case let .help(_, text):
                Text(verbatim: text)
                    .font(.footnote)
                    .foregroundStyle(Color.groupedMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 16)
            case .divider:
                Rectangle()
                    .fill(Color.hairlineStrong)
                    .frame(height: 1)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .accessibilityHidden(true)
            }
        }
    }

    @ViewBuilder
    private func card(title: String?, fields: [TemplateField], onEdit: (() -> Void)?) -> some View {
        if let title {
            HStack(alignment: .top, spacing: 8) {
                Text(verbatim: title)
                    .font(.title2.bold())
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let onEdit {
                    Spacer(minLength: 0)
                    pencil(title, onEdit: onEdit)
                }
            }
            .padding(.horizontal, 4)
            .padding(.top, 8)
        }
        let items = CardItem.items(of: fields)
        if !items.isEmpty {
            ContactCard {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    switch item {
                    case let .field(field):
                        FieldView(field: field, isFirst: index == 0, context: context)
                    case let .images(fields):
                        CardRow(isFirst: index == 0) {
                            ImagesRowView(fields: fields, images: context.images, onOpen: context.onOpenImage)
                        }
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// "Edit Basic information": the pencil beside a section's title.
    private func pencil(_ title: String, onEdit: @escaping () -> Void) -> some View {
        Button(action: onEdit) {
            Image(systemName: "pencil")
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.action)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: String(format: localizedText("section_edit_label %@", locale: locale), locale: locale, title)))
        .accessibilityInputLabels([Text("section_edit_edit"), Text(verbatim: title)])
    }

    private var emptyPage: some View {
        VStack(spacing: 10) {
            Image(systemName: "doc")
                .font(.title)
                .foregroundStyle(Color.groupedMuted)
                .frame(width: 64, height: 64)
                .background(Color.groupedCard, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .accessibilityHidden(true)
            Text(verbatim: String(format: localizedText("contact_page_empty_title", locale: locale), locale: locale, page.label))
                .font(.title2.bold())
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: String(format: localizedText("contact_empty_page", locale: locale), locale: locale, contactName))
                .font(.body)
                .foregroundStyle(Color.groupedMuted)
            // Writing comes later: shown, inactive (009 FR-011).
            Button {} label: {
                Text("contact_add_details")
                    .font(.body.weight(.semibold))
                    .padding(.horizontal, 24)
                    .frame(minHeight: 50)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .disabled(true)
            .padding(.top, 6)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .padding(24)
        .padding(.top, 24)
    }
}
