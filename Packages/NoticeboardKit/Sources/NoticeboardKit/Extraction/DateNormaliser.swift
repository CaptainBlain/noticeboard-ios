import Foundation

/// Turns the date and time strings from the extraction schema into real `Date` values.
///
/// - Full dates (`2026-06-14`) are used as given.
/// - Dates without a year (`--06-14`, or `06-14`) become the next occurrence on or after today.
/// - An end time earlier than the start time on the same day is treated as running past midnight.
public struct DateNormaliser: Sendable {
    public struct Result: Equatable, Sendable {
        public var start: Date?
        public var end: Date?
        public var isAllDay: Bool
        public var yearWasInferred: Bool
    }

    public var calendar: Calendar
    public var referenceDate: Date

    public init(calendar: Calendar, referenceDate: Date) {
        self.calendar = calendar
        self.referenceDate = referenceDate
    }

    public func normalise(startDate: String?, startTime: String?, endDate: String?, endTime: String?) -> Result {
        let startTimeParts = startTime.flatMap(Self.parseTime)
        guard let (startDay, startYearInferred) = startDate.flatMap({ resolveDay($0, onOrAfter: referenceDate) }),
              let start = combine(startDay, startTimeParts)
        else {
            return Result(start: nil, end: nil, isAllDay: false, yearWasInferred: false)
        }

        let isAllDay = startTimeParts == nil
        let endTimeParts = endTime.flatMap(Self.parseTime)

        var endDay: Date?
        if let endDate, let (day, _) = resolveDay(endDate, onOrAfter: startDay) {
            endDay = day
        } else if endTimeParts != nil {
            endDay = startDay
        }

        var end: Date?
        if let endDay {
            if isAllDay {
                end = endDay >= startDay ? endDay : nil
            } else if let endTimeParts, var candidate = combine(endDay, endTimeParts) {
                if candidate <= start, calendar.isDate(endDay, inSameDayAs: startDay) {
                    candidate = calendar.date(byAdding: .day, value: 1, to: candidate) ?? candidate
                }
                end = candidate > start ? candidate : nil
            } else if endTimeParts == nil, endDay > startDay {
                // An end date with no end time: finish at the end of that day.
                end = calendar.date(bySettingHour: 23, minute: 59, second: 0, of: endDay)
            }
        }

        return Result(start: start, end: end, isAllDay: isAllDay, yearWasInferred: startYearInferred)
    }

    /// Resolves a date string to the start of that day. Yearless dates pick the next occurrence
    /// on or after `anchor`'s day.
    func resolveDay(_ string: String, onOrAfter anchor: Date) -> (Date, yearInferred: Bool)? {
        let trimmed = string.trimmingCharacters(in: .whitespaces)
        let parts = trimmed.split(separator: "-", omittingEmptySubsequences: true).map(String.init)

        if parts.count == 3, parts[0].count == 4,
           let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]) {
            return validDate(year: year, month: month, day: day).map { ($0, false) }
        }

        if parts.count == 2, let month = Int(parts[0]), let day = Int(parts[1]) {
            let anchorDay = calendar.startOfDay(for: anchor)
            let anchorYear = calendar.component(.year, from: anchorDay)
            // Eight years covers 29 February.
            for year in anchorYear...(anchorYear + 8) {
                if let date = validDate(year: year, month: month, day: day), date >= anchorDay {
                    return (date, true)
                }
            }
        }
        return nil
    }

    func validDate(year: Int, month: Int, day: Int) -> Date? {
        let components = DateComponents(year: year, month: month, day: day)
        guard let date = calendar.date(from: components) else { return nil }
        let check = calendar.dateComponents([.year, .month, .day], from: date)
        guard check.year == year, check.month == month, check.day == day else { return nil }
        return date
    }

    func combine(_ day: Date, _ time: (hour: Int, minute: Int)?) -> Date? {
        guard let time else { return day }
        return calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: day)
    }

    static func parseTime(_ string: String) -> (hour: Int, minute: Int)? {
        let parts = string.trimmingCharacters(in: .whitespaces).split(separator: ":")
        guard parts.count >= 2,
              let hour = Int(parts[0]), let minute = Int(parts[1]),
              (0...23).contains(hour), (0...59).contains(minute)
        else { return nil }
        return (hour, minute)
    }
}
