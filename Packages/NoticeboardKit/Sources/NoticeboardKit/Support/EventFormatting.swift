import Foundation

/// Human friendly date text. Ranges are joined with words rather than dash characters.
public struct EventFormatting: Sendable {
    public var calendar: Calendar
    public var locale: Locale

    public init(calendar: Calendar = .autoupdatingCurrent, locale: Locale = .autoupdatingCurrent) {
        self.calendar = calendar
        self.locale = locale
    }

    /// "Sat 14 Jun, 19:00 to 22:00", "Sat 14 Jun, all day", "Fri 13 Jun to Sun 15 Jun".
    public func schedule(start: Date, end: Date?, isAllDay: Bool) -> String {
        let day = dayText(start)
        if isAllDay {
            if let end, !calendar.isDate(end, inSameDayAs: start) {
                return "\(day) to \(dayText(end))"
            }
            return "\(day), all day"
        }
        guard let end else { return "\(day), \(timeText(start))" }
        if calendar.isDate(end, inSameDayAs: start) || end.timeIntervalSince(start) < 12 * 60 * 60 {
            return "\(day), \(timeText(start)) to \(timeText(end))"
        }
        return "\(day), \(timeText(start)) to \(dayText(end)), \(timeText(end))"
    }

    public func dayText(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).weekday(.abbreviated).day().month(.abbreviated))
    }

    public func timeText(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).hour().minute())
    }

    /// The large number on a date tile.
    public func dayNumber(_ date: Date) -> String {
        String(calendar.component(.day, from: date))
    }

    /// The short month above the day number, upper cased by the view.
    public func monthAbbreviation(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month(.abbreviated))
    }

    /// Plain text for the share sheet.
    public func shareText(for event: SavedEvent) -> String {
        var lines = [event.title, schedule(start: event.startDate, end: event.endDate, isAllDay: event.isAllDay)]
        if let location = event.locationQuery { lines.append(location) }
        if let price = event.price { lines.append(price) }
        if let summary = event.summary { lines.append("\n\(summary)") }
        if let link = event.bookingLink { lines.append("\n\(link)") }
        return lines.joined(separator: "\n")
    }
}
