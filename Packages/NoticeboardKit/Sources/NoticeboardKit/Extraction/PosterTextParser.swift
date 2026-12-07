import Foundation

/// One line of text read from a poster or message.
public struct RecognisedLine: Sendable, Equatable {
    public var text: String
    /// How tall the text was relative to the image, from 0 to 1. Zero when unknown, as for pasted text.
    public var prominence: Double

    public init(_ text: String, prominence: Double = 0) {
        self.text = text
        self.prominence = prominence
    }

    /// Splits pasted text into lines with no size information.
    public static func lines(in text: String) -> [RecognisedLine] {
        text.split(whereSeparator: \.isNewline).map { RecognisedLine(String($0)) }
    }
}

/// Picks the title, date, times, venue, address, price and booking link out of plain lines of text,
/// without a network connection.
///
/// It only fills a field when the text clearly states it: a date needs a day and a month, a price
/// needs a pound sign or the word "free", and an address needs a UK postcode. Organiser, summary and
/// category are left for the person to add. Dates are read the British way, so 03/04 is 3 April.
public struct PosterTextParser: Sendable {
    public var context: ExtractionContext

    public init(context: ExtractionContext) {
        self.context = context
    }

    public func parse(text: String) -> ExtractedEvent {
        parse(RecognisedLine.lines(in: text))
    }

    public func parse(_ input: [RecognisedLine]) -> ExtractedEvent {
        let lines = input
            .map { RecognisedLine(Self.tidy($0.text), prominence: $0.prominence) }
            .filter { !$0.text.isEmpty }
        var used = Set<Int>()
        var event = ExtractedEvent()

        // Date, with times from the same line when it has them.
        var day: DayMonth?
        var times: TimeRange?
        for (index, line) in lines.enumerated() {
            if let found = Self.dayMonth(in: line.text) {
                day = found
                times = Self.timeRange(in: line.text)
                used.insert(index)
                break
            }
        }
        if times == nil {
            for (index, line) in lines.enumerated() where !used.contains(index) {
                if let found = Self.timeRange(in: line.text) {
                    times = found
                    if Self.isMostlyTime(line.text) { used.insert(index) }
                    break
                }
            }
        }
        if let day {
            let normalised = DateNormaliser(calendar: context.calendar, referenceDate: context.referenceDate).normalise(
                startDate: day.isoString,
                startTime: times?.start.isoString,
                endDate: nil,
                endTime: times?.end?.isoString
            )
            event.start = normalised.start
            event.end = normalised.end
            event.isAllDay = normalised.isAllDay
            event.yearWasInferred = normalised.yearWasInferred
        }

        // Booking link.
        for (index, line) in lines.enumerated() {
            if let url = Self.webLink(in: line.text) {
                event.bookingURL = url
                if line.text.count <= url.absoluteString.count + 12 { used.insert(index) }
                break
            }
        }

        // Price.
        for (index, line) in lines.enumerated() {
            guard let match = Self.firstMatch(Self.pricePattern, in: line.text) else { continue }
            if used.contains(index) || line.text.count > 40 {
                event.price = Self.sentenceCase(match)
            } else {
                event.price = line.text
                used.insert(index)
            }
            break
        }

        // Address and venue.
        for (index, line) in lines.enumerated() where !used.contains(index) {
            guard let venue = Self.firstCapture(Self.venuePrefixPattern, in: line.text) else { continue }
            event.venue = Self.softenCapitals(venue)
            used.insert(index)
            break
        }
        for (index, line) in lines.enumerated() where !used.contains(index) {
            guard Self.firstMatch(Self.postcodePattern, in: line.text.uppercased()) != nil else { continue }
            var address = line.text
            let parts = address.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            if event.venue == nil, parts.count >= 3, !parts[0].contains(where: \.isNumber) {
                event.venue = Self.softenCapitals(parts[0])
                address = parts.dropFirst().joined(separator: ", ")
            } else if event.venue == nil, index > 0, !used.contains(index - 1),
                      Self.looksLikeName(lines[index - 1].text) {
                event.venue = Self.softenCapitals(lines[index - 1].text)
                used.insert(index - 1)
            }
            event.address = address
            used.insert(index)
            break
        }

        // Title: the most prominent remaining line, or the first one for pasted text. On a poster,
        // a title set over two lines in the same size is joined back together.
        let candidates = lines.indices.filter { !used.contains($0) && Self.looksLikeName(lines[$0].text) }
        if let best = candidates.max(by: { lines[$0].prominence < lines[$1].prominence || (lines[$0].prominence == lines[$1].prominence && $0 > $1) }) {
            var title = lines[best].text
            let size = lines[best].prominence
            if size > 0 {
                var next = best + 1
                while next < lines.count, candidates.contains(next), lines[next].prominence >= size * 0.85 {
                    title += " " + lines[next].text
                    next += 1
                }
            }
            event.title = Self.softenCapitals(title)
        }

        return event
    }

    // MARK: - Dates and times

    struct DayMonth: Equatable {
        var year: Int?
        var month: Int
        var day: Int

        var isoString: String {
            if let year { String(format: "%04d-%02d-%02d", year, month, day) } else { String(format: "--%02d-%02d", month, day) }
        }
    }

    struct Time: Equatable {
        var hour: Int
        var minute: Int
        var isoString: String { String(format: "%02d:%02d", hour, minute) }
    }

    struct TimeRange: Equatable {
        var start: Time
        var end: Time?
    }

    private static let months = "(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)"

    static func dayMonth(in text: String) -> DayMonth? {
        if let groups = captures("\\b(\\d{1,2})(?:st|nd|rd|th)?\\s+(?:of\\s+)?\(months)\\.?(?:,?\\s+(\\d{4}))?\\b", in: text),
           let day = groups[0].flatMap(Int.init), let month = monthNumber(groups[1]) {
            return valid(DayMonth(year: groups[2].flatMap(Int.init), month: month, day: day))
        }
        if let groups = captures("\\b\(months)\\.?\\s+(\\d{1,2})(?:st|nd|rd|th)?(?:,?\\s+(\\d{4}))?\\b", in: text),
           let month = monthNumber(groups[0]), let day = groups[1].flatMap(Int.init) {
            return valid(DayMonth(year: groups[2].flatMap(Int.init), month: month, day: day))
        }
        if let groups = captures("\\b(\\d{1,2})/(\\d{1,2})(?:/(\\d{4}|\\d{2}))?\\b", in: text),
           let day = groups[0].flatMap(Int.init), let month = groups[1].flatMap(Int.init) {
            let year = groups[2].flatMap(Int.init).map { $0 < 100 ? 2000 + $0 : $0 }
            return valid(DayMonth(year: year, month: month, day: day))
        }
        return nil
    }

    private static func valid(_ value: DayMonth) -> DayMonth? {
        (1...12).contains(value.month) && (1...31).contains(value.day) ? value : nil
    }

    private static func monthNumber(_ name: String?) -> Int? {
        guard let prefix = name?.lowercased().prefix(3) else { return nil }
        let names = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
        return names.firstIndex(of: String(prefix)).map { $0 + 1 }
    }

    private static let clock = "(\\d{1,2})(?:[:.](\\d{2}))?"
    private static let rangeJoin = "\\s*(?:-|\u{2013}|\u{2014}|to|until|till)\\s*"

    static func timeRange(in text: String) -> TimeRange? {
        // 7pm to 10pm, 7 to 10pm, 7.30-11pm, 11am-2pm.
        if let groups = captures("\\b\(clock)\\s*(am|pm)?\(rangeJoin)\(clock)\\s*(am|pm)\\b", in: text),
           let endHour = groups[3].flatMap(Int.init), let startHour = groups[0].flatMap(Int.init) {
            let endMeridiem = groups[5]
            guard let end = twelveHour(endHour, groups[4], endMeridiem) else { return nil }
            var start = twelveHour(startHour, groups[1], groups[2] ?? endMeridiem)
            if groups[2] == nil, let shared = start, shared.hour * 60 + shared.minute > end.hour * 60 + end.minute {
                start = twelveHour(startHour, groups[1], "am")
            }
            return start.map { TimeRange(start: $0, end: end) }
        }
        // 19:00-22:30.
        if let groups = captures("\\b([01]?\\d|2[0-3]):([0-5]\\d)\(rangeJoin)([01]?\\d|2[0-3]):([0-5]\\d)\\b", in: text),
           let startHour = groups[0].flatMap(Int.init), let startMinute = groups[1].flatMap(Int.init),
           let endHour = groups[2].flatMap(Int.init), let endMinute = groups[3].flatMap(Int.init) {
            return TimeRange(start: Time(hour: startHour, minute: startMinute), end: Time(hour: endHour, minute: endMinute))
        }
        // A single 7.30pm.
        if let groups = captures("\\b\(clock)\\s*(am|pm)\\b", in: text),
           let hour = groups[0].flatMap(Int.init), let time = twelveHour(hour, groups[1], groups[2]) {
            return TimeRange(start: time, end: nil)
        }
        // A single 19:30.
        if let groups = captures("\\b([01]?\\d|2[0-3]):([0-5]\\d)\\b", in: text),
           let hour = groups[0].flatMap(Int.init), let minute = groups[1].flatMap(Int.init) {
            return TimeRange(start: Time(hour: hour, minute: minute), end: nil)
        }
        if text.range(of: "\\b(?:noon|midday)\\b", options: [.regularExpression, .caseInsensitive]) != nil {
            return TimeRange(start: Time(hour: 12, minute: 0), end: nil)
        }
        return nil
    }

    private static func twelveHour(_ hour: Int, _ minutes: String?, _ meridiem: String?) -> Time? {
        let minute = minutes.flatMap(Int.init) ?? 0
        guard (1...12).contains(hour), (0...59).contains(minute), let meridiem = meridiem?.lowercased() else { return nil }
        let base = hour % 12
        return Time(hour: meridiem == "pm" ? base + 12 : base, minute: minute)
    }

    /// True when a line is little more than a time, such as "Doors 7pm".
    private static func isMostlyTime(_ text: String) -> Bool {
        let letters = text.replacingOccurrences(of: "(?i)\\b(?:am|pm|doors|from|to|until|till|noon|midday|start|starts)\\b", with: "", options: .regularExpression)
            .filter(\.isLetter)
        return letters.count <= 3
    }

    // MARK: - Other fields

    /// A pound amount anywhere, or "free" on its own line or as "entry free", so a title such as
    /// "Free Jazz Night" is not read as a price.
    private static let pricePattern = "\u{00A3}\\s?\\d+(?:\\.\\d{2})?|^free(?:\\s+(?:entry|admission|event|to attend|for all|for everyone))?[.!]?$|\\b(?:entry|admission)\\s*(?::|is)?\\s*free\\b"
    private static let postcodePattern = "\\b[A-Z]{1,2}\\d[A-Z\\d]?\\s*\\d[A-Z]{2}\\b"
    private static let venuePrefixPattern = "^(?:at|venue|where|location|place)\\s*[:\\-]?\\s+(.+)$"

    private static func webLink(in text: String) -> URL? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        for match in detector.matches(in: text, range: range) {
            if let url = match.url, let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" {
                return url
            }
        }
        return nil
    }

    /// A line that reads like a name rather than a number, link or stray mark.
    private static func looksLikeName(_ text: String) -> Bool {
        text.filter(\.isLetter).count >= 3 && text.count <= 80 && webLink(in: text) == nil
    }

    // MARK: - Text helpers

    private static func tidy(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// Posters are often set in capitals; "WINTER VOICES" reads better as "Winter Voices".
    static func softenCapitals(_ text: String) -> String {
        let letters = text.filter(\.isLetter)
        guard letters.count >= 4, letters.allSatisfy(\.isUppercase) else { return text }
        return text.split(separator: " ", omittingEmptySubsequences: false).map { word in
            guard let first = word.first else { return "" }
            return String(first) + word.dropFirst().lowercased()
        }.joined(separator: " ")
    }

    private static func sentenceCase(_ text: String) -> String {
        guard let first = text.first else { return text }
        return first.uppercased() + text.dropFirst().lowercased()
    }

    private static func firstMatch(_ pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .anchorsMatchLines]),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range, in: text)
        else { return nil }
        return String(text[range])
    }

    private static func firstCapture(_ pattern: String, in text: String) -> String? {
        captures(pattern, in: text)?.first.flatMap { $0 }?.trimmingCharacters(in: .whitespaces)
    }

    /// The capture groups of the first case-insensitive match, with `nil` for groups that did not take part.
    private static func captures(_ pattern: String, in text: String) -> [String?]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text))
        else { return nil }
        return (1..<match.numberOfRanges).map { index in
            Range(match.range(at: index), in: text).map { String(text[$0]) }
        }
    }
}
