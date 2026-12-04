import SwiftUI

/// A template page of the contact: each section as its blocks (titled cards of fields, help texts,
/// dividers), each field drawn as its type asks. A page with no field shows the design's empty state.
/// Stateless. See `specs/010-contact-page-fields/contracts/ui.md`.
struct TemplatePageView: View {
    let page: TemplatePage
    let contactName: String
    let context: FieldContext

    @Environment(\.locale) private var locale

    var body: some View {
        let blocks = page.sections.flatMap(\.blocks)
        VStack(alignment: .leading, spacing: 8) {
            if blocks.isEmpty {
                emptyPage
            }
            ForEach(blocks) { block in
                switch block {
                case let .card(_, title, fields):
                    card(title: title, fields: fields)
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
    }

    @ViewBuilder
    private func card(title: String?, fields: [TemplateField]) -> some View {
        if let title {
            Text(verbatim: title)
                .font(.title2.bold())
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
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
