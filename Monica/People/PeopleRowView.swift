import SwiftUI

/// One person of the People list: face, name, star, "Me", second line, and how long ago they last
/// spoke. One VoiceOver element, not a button: a person cannot be opened yet. Stateless. See
/// `specs/007-contacts-list/contracts/ui.md`.
struct PeopleRowView: View {
    let row: ContactRow
    let face: Face
    let photo: Data?
    let today: Day

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        layout {
            FaceView(face: face, photo: photo, size: 40)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    nameLine
                    if let detail = row.shownDetail(locale: locale) {
                        Text(verbatim: detail)
                            .font(.subheadline)
                            .foregroundStyle(Color.groupedMuted)
                    }
                }
                Spacer(minLength: 0)
                if let lastSpoke = row.shownLastSpoke(today: today, locale: locale) {
                    Text(verbatim: lastSpoke)
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(Color.groupedMuted)
                }
            }
        }
        .frame(minHeight: 54)
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: row.spokenLabel(today: today, locale: locale)))
    }

    private var nameLine: some View {
        HStack(spacing: 6) {
            Text(verbatim: row.shownName(locale: locale))
                .font(.body)
                .foregroundStyle(Color.ink)
            if row.isFavourite {
                Image(systemName: "star.fill")
                    .font(.footnote)
                    .foregroundStyle(Color.groupedMuted)
            }
            if row.isMe {
                Text("people_me")
                    .font(.subheadline)
                    .foregroundStyle(Color.groupedMuted)
            }
        }
    }
}
