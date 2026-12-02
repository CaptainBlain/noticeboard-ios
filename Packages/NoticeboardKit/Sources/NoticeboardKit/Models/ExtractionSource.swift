import Foundation

/// What the user gave us to read.
public enum ExtractionSource: Sendable, Equatable {
    /// A JPEG prepared by `ImagePreparer`.
    case image(jpeg: Data)
    /// Text pasted from a message, email or note.
    case text(String)
    /// Readable text pulled from a web page the user linked to.
    case webPage(url: URL, text: String)

    var isEmpty: Bool {
        switch self {
        case .image(let jpeg): jpeg.isEmpty
        case .text(let text): text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .webPage(_, let text): text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }
}

/// The user's frame of reference, so dates and prices are read the way they would read them.
public struct ExtractionContext: Sendable, Equatable {
    public var locale: Locale
    public var timeZone: TimeZone
    public var referenceDate: Date

    public init(locale: Locale, timeZone: TimeZone, referenceDate: Date) {
        self.locale = locale
        self.timeZone = timeZone
        self.referenceDate = referenceDate
    }

    public static func current(now: Date = .now) -> ExtractionContext {
        ExtractionContext(locale: .autoupdatingCurrent, timeZone: .autoupdatingCurrent, referenceDate: now)
    }

    /// A Gregorian calendar in the user's time zone.
    public var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.locale = locale
        return calendar
    }
}
