import Foundation

/// Structured event details produced by an `EventExtractor`.
///
/// Every field is optional because a poster or message rarely carries everything.
/// A `nil` value means the source did not state it; extractors never fill gaps with guesses.
public struct ExtractedEvent: Codable, Equatable, Hashable, Sendable {
    public var title: String?
    public var start: Date?
    public var end: Date?
    public var isAllDay: Bool
    public var venue: String?
    public var address: String?
    public var price: String?
    public var organiser: String?
    public var bookingURL: URL?
    public var summary: String?
    public var category: EventCategory
    /// Short notes from the extractor about anything ambiguous or unreadable.
    public var notes: [String]
    /// True when the source gave a day and month but no year, so the next occurrence was assumed.
    public var yearWasInferred: Bool

    public init(
        title: String? = nil,
        start: Date? = nil,
        end: Date? = nil,
        isAllDay: Bool = false,
        venue: String? = nil,
        address: String? = nil,
        price: String? = nil,
        organiser: String? = nil,
        bookingURL: URL? = nil,
        summary: String? = nil,
        category: EventCategory = .other,
        notes: [String] = [],
        yearWasInferred: Bool = false
    ) {
        self.title = title
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
        self.venue = venue
        self.address = address
        self.price = price
        self.organiser = organiser
        self.bookingURL = bookingURL
        self.summary = summary
        self.category = category
        self.notes = notes
        self.yearWasInferred = yearWasInferred
    }

    /// Fields the source did not contain, so the review screen can say so.
    public var missingFields: Set<EventField> {
        var missing = Set<EventField>()
        if title.isBlank { missing.insert(.title) }
        if start == nil { missing.insert(.start) }
        if end == nil { missing.insert(.end) }
        if venue.isBlank { missing.insert(.venue) }
        if address.isBlank { missing.insert(.address) }
        if price.isBlank { missing.insert(.price) }
        if organiser.isBlank { missing.insert(.organiser) }
        if bookingURL == nil { missing.insert(.bookingLink) }
        if summary.isBlank { missing.insert(.summary) }
        return missing
    }

    /// True when nothing useful came back at all.
    public var isEmpty: Bool {
        missingFields.count == EventField.allCases.count
    }
}

extension Optional where Wrapped == String {
    var isBlank: Bool {
        self?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true
    }
}
