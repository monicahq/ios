// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// A relation: the face of a contact or the icon of a record, its name and kind. A contact of the
/// vault opens their page; anything else does not react.
struct RelationRowView: View {
    let label: String
    let record: RelatedRecord
    let opensContactID: String?
    let onOpen: (String) -> Void

    @ScaledMetric(relativeTo: .body) private var squareSize: CGFloat = 36

    var body: some View {
        if let opensContactID {
            Button { onOpen(opensContactID) } label: { content }
                .buttonStyle(.plain)
                .accessibilityHint(Text("contact_opens_page"))
        } else {
            content
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: label)
                .font(.footnote)
                .foregroundStyle(Color.groupedMuted)
            HStack(spacing: 10) {
                if record.kind == .contact {
                    FaceView(face: Face(id: record.id, name: record.name), photo: nil, size: 36, maxSize: 48)
                } else {
                    Image(systemName: "building.2")
                        .font(.subheadline)
                        .foregroundStyle(Color.ink)
                        .frame(width: min(squareSize, 48), height: min(squareSize, 48))
                        .background(Color.groupedPage, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: record.name)
                        .font(.body)
                        .foregroundStyle(Color.ink)
                    kindLine
                        .font(.subheadline)
                        .foregroundStyle(Color.groupedMuted)
                }
                Spacer(minLength: 0)
                if opensContactID != nil {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.groupedMuted)
                        .accessibilityHidden(true)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var kindLine: some View {
        switch record.kind {
        case .contact:
            Text("contact_record_contact")
        case .entity, .other:
            if let entityType = record.entityType, !entityType.isEmpty {
                Text(verbatim: entityType)
            }
        }
    }
}
