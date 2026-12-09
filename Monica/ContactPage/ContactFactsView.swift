// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The facts card under the header: Last in touch, Reminders and Template, each a label above its
/// value, read as one element. Stateless.
struct ContactFactsView: View {
    let facts: [Fact]

    var body: some View {
        ContactCard {
            ForEach(Array(facts.enumerated()), id: \.element) { index, fact in
                LabelledValue(label: fact.kind.label, value: fact.value, isFirst: index == 0)
            }
        }
    }
}

extension Fact.Kind {
    var label: LocalizedStringResource {
        switch self {
        case .lastInTouch: "contact_last_in_touch"
        case .reminders: "contact_reminders_fact"
        case .template: "contact_template"
        }
    }
}

/// A label above its value, inside a card, with a hairline above all but the first.
struct LabelledValue<Value: View>: View {
    let label: LocalizedStringResource?
    let labelText: String?
    let isFirst: Bool
    @ViewBuilder let value: () -> Value

    init(label: LocalizedStringResource, isFirst: Bool, @ViewBuilder value: @escaping () -> Value) {
        self.label = label
        labelText = nil
        self.isFirst = isFirst
        self.value = value
    }

    init(labelText: String, isFirst: Bool, @ViewBuilder value: @escaping () -> Value) {
        label = nil
        self.labelText = labelText
        self.isFirst = isFirst
        self.value = value
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Group {
                if let label {
                    Text(label)
                } else {
                    Text(verbatim: labelText ?? "")
                }
            }
            .font(.footnote)
            .foregroundStyle(Color.groupedMuted)
            value()
                .font(.body)
                .foregroundStyle(Color.ink)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        // "Label, value": one element, a link keeping its trait.
        .accessibilityElement(children: .combine)
        .padding(.vertical, 10)
        .padding(.trailing, 16)
        .overlay(alignment: .top) {
            if !isFirst {
                Rectangle().fill(Color.hairline).frame(height: 0.5)
            }
        }
        .padding(.leading, 16)
    }
}

extension LabelledValue where Value == Text {
    init(label: LocalizedStringResource, value: String, isFirst: Bool) {
        self.init(label: label, isFirst: isFirst) { Text(verbatim: value) }
    }
}

/// A rounded card of the grouped page, as the dashboard's.
struct ContactCard<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0, content: content)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.groupedCard, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .accessibilityElement(children: .contain)
    }
}

/// The heading of a block of the page, with its action on the trailing side, inactive until
/// writing exists in the app; under the heading at accessibility text sizes.
struct BlockHeading: View {
    let title: LocalizedStringResource
    /// The action's text; nil for none.
    var action: LocalizedStringResource?
    /// What VoiceOver says for the action, when its text alone is not clear ("Add a reminder").
    var actionLabel: LocalizedStringResource?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        layout {
            Text(title)
                .font(.title2.bold())
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: 0)
            }
            if let action {
                InactiveTextButton(text: action, label: actionLabel ?? action)
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 8)
    }
}

/// A text button drawn but inactive until writing exists in the app: muted, still 44 pt tall, read
/// as dimmed by VoiceOver.
struct InactiveTextButton: View {
    let text: LocalizedStringResource
    var label: LocalizedStringResource?

    var body: some View {
        Button {} label: {
            Text(text)
                .font(.body.weight(.medium))
                .foregroundStyle(Color.groupedMuted)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(true)
        .accessibilityLabel(Text(label ?? text))
    }
}

/// A part that is loading or failed, in place of its block or tab.
struct PartPlaceholder: View {
    /// Nil while loading.
    let error: AuthError?
    let name: LocalizedStringResource
    let onRetry: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        if let error {
            ContactCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text(verbatim: String(
                        format: localizedText("contact_block_error", locale: locale), locale: locale, String(localized: name)
                    ))
                    Text(error.message)
                        .foregroundStyle(Color.groupedMuted)
                    Button("contact_try_again", action: onRetry)
                        .buttonStyle(TextButtonStyle())
                        .accessibilityHint(Text(name))
                        .padding(.leading, -12)
                }
                .font(.subheadline)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(16)
            }
        } else {
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: 60)
                .accessibilityLabel(Text(verbatim: String(
                    format: localizedText("contact_block_loading", locale: locale), locale: locale, String(localized: name)
                )))
        }
    }
}

/// A line said when a block holds nothing, muted, in a card.
struct EmptyBlockText: View {
    let text: String

    var body: some View {
        ContactCard {
            Text(verbatim: text)
                .font(.subheadline)
                .foregroundStyle(Color.groupedMuted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(16)
        }
    }
}
