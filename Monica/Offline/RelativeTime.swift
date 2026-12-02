import Foundation

/// How long ago `date` was, in the person's language: "3 hours ago", "yesterday", "il y a 3 jours".
/// Under a minute ago, or in the future (a phone clock behind the instance's), it is "now". Used by
/// the "not up to date" line and by a vault's opened line, so both say time the same way.
func relativeTime(_ date: Date, now: Date, locale: Locale) -> String {
    let formatter = RelativeDateTimeFormatter()
    formatter.locale = locale
    formatter.unitsStyle = .full
    formatter.dateTimeStyle = .named
    let shown = now.timeIntervalSince(date) < 60 ? now : date
    return formatter.localizedString(for: shown, relativeTo: now)
}

/// The app's texts in `locale`'s language, English when the app does not speak it: for a text built
/// outside a view, such as an announcement or a spoken label, in the language the screen shows.
func localizedBundle(for locale: Locale) -> Bundle {
    for language in [locale.language.languageCode?.identifier, "en"].compactMap(\.self) {
        if let path = Bundle.main.path(forResource: language, ofType: "lproj"), let bundle = Bundle(path: path) {
            return bundle
        }
    }
    return .main
}
