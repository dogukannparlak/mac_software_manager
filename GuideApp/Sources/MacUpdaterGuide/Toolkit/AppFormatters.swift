import Foundation

enum AppConstants {
    static let guideWindowID = "guide"
    static let hideDockIconKey = "com.macupdater.guide.hideDockIcon"
}

@MainActor
enum AppFormatters {
    private static var relativeFormatters: [AppLanguage: RelativeDateTimeFormatter] = [:]

    static func relativeDate(_ date: Date, language: AppLanguage, now: Date = Date()) -> String {
        let formatter: RelativeDateTimeFormatter
        if let cached = relativeFormatters[language] {
            formatter = cached
        } else {
            let created = RelativeDateTimeFormatter()
            created.locale = Locale(identifier: language.rawValue)
            created.unitsStyle = .full
            relativeFormatters[language] = created
            formatter = created
        }
        return formatter.localizedString(for: date, relativeTo: now)
    }
}
