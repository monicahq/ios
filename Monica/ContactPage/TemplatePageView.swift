import SwiftUI

/// A template page of the contact: each section a heading and a card of fields, each field its label
/// above the value the instance wrote, as received. A phone, an email or a web address is a link; a
/// repeating field lists its rows. Any field type shows, even one the app does not know. Stateless.
/// See `specs/009-contact-view/research.md`, R3 and R5.
struct TemplatePageView: View {
    let page: TemplatePage
    let contactName: String

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if page.sections.isEmpty {
                EmptyBlockText(text: String(format: localizedText("contact_empty_page", locale: locale), locale: locale, contactName))
            }
            ForEach(page.sections) { section in
                Text(verbatim: section.title)
                    .font(.title2.bold())
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, 4)
                    .padding(.top, 8)
                ContactCard {
                    ForEach(Array(section.fields.enumerated()), id: \.element.id) { index, field in
                        FieldView(field: field, isFirst: index == 0)
                    }
                }
            }
        }
    }
}

/// One field: its label above what it holds. Stateless.
struct FieldView: View {
    let field: TemplateField
    let isFirst: Bool

    var body: some View {
        switch field.shown {
        case let .rows(rows):
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: field.label)
                    .font(.footnote)
                    .foregroundStyle(Color.groupedMuted)
                    .padding(.leading, 16)
                    .padding(.top, 10)
                ForEach(Array(rows.enumerated()), id: \.element.id) { rowIndex, row in
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(row.fields.enumerated()), id: \.element.id) { index, subfield in
                            FieldView(field: subfield, isFirst: index == 0)
                        }
                    }
                    .padding(.leading, 12)
                    .accessibilityElement(children: .contain)
                    .overlay(alignment: .top) {
                        if rowIndex > 0 {
                            Rectangle().fill(Color.hairline).frame(height: 0.5).padding(.leading, 16)
                        }
                    }
                }
            }
            .overlay(alignment: .top) {
                if !isFirst {
                    Rectangle().fill(Color.hairline).frame(height: 0.5).padding(.leading, 16)
                }
            }
        default:
            LabelledValue(labelText: field.label, isFirst: isFirst) {
                value
            }
        }
    }

    @ViewBuilder
    private var value: some View {
        switch field.shown {
        case .hidden:
            Label {
                Text("contact_hidden")
            } icon: {
                Image(systemName: "eye.slash")
            }
            .foregroundStyle(Color.groupedMuted)
            .accessibilityLabel(Text("contact_hidden_value"))
        case .notRecorded:
            Text("contact_not_recorded")
                .foregroundStyle(Color.groupedMuted)
        case let .text(text):
            if let link = field.link {
                Link(destination: link) {
                    Text(verbatim: text)
                        .foregroundStyle(Color.action)
                        .multilineTextAlignment(.leading)
                }
            } else {
                Text(verbatim: text)
            }
        case let .file(name):
            Label {
                Text(verbatim: name)
            } icon: {
                Image(systemName: "doc")
                    .accessibilityHidden(true)
            }
        case .rows:
            EmptyView()
        }
    }
}
