import Foundation

/// The editable form state behind the review and edit screens.
public struct EventDraft: Hashable, Sendable {
    public var title: String
    public var start: Date
    public var hasEnd: Bool
    public var end: Date
    public var isAllDay: Bool
    public var venue: String
    public var address: String
    public var price: String
    public var organiser: String
    public var bookingLink: String
    public var summary: String
    public var category: EventCategory
    /// Fields the source did not contain. The review screen marks these gently.
    public var missingFields: Set<EventField>
    public var notes: [String]
    public var yearWasInferred: Bool

    public init(
        title: String = "",
        start: Date,
        hasEnd: Bool = false,
        end: Date? = nil,
        isAllDay: Bool = false,
        venue: String = "",
        address: String = "",
        price: String = "",
        organiser: String = "",
        bookingLink: String = "",
        summary: String = "",
        category: EventCategory = .other,
        missingFields: Set<EventField> = [],
        notes: [String] = [],
        yearWasInferred: Bool = false
    ) {
        self.title = title
        self.start = start
        self.hasEnd = hasEnd
        self.end = end ?? start.addingTimeInterval(2 * 60 * 60)
        self.isAllDay = isAllDay
        self.venue = venue
        self.address = address
        self.price = price
        self.organiser = organiser
        self.bookingLink = bookingLink
        self.summary = summary
        self.category = category
        self.missingFields = missingFields
        self.notes = notes
        self.yearWasInferred = yearWasInferred
    }

    /// Prefills the form from an extraction. A missing start becomes the next whole hour so the
    /// date picker has somewhere sensible to begin, and stays flagged as missing.
    public init(extracted: ExtractedEvent, now: Date = .now, calendar: Calendar = .current) {
        let fallbackStart = calendar.nextDate(after: now, matching: DateComponents(minute: 0), matchingPolicy: .nextTime) ?? now
        self.init(
            title: extracted.title ?? "",
            start: extracted.start ?? fallbackStart,
            hasEnd: extracted.end != nil,
            end: extracted.end,
            isAllDay: extracted.isAllDay,
            venue: extracted.venue ?? "",
            address: extracted.address ?? "",
            price: extracted.price ?? "",
            organiser: extracted.organiser ?? "",
            bookingLink: extracted.bookingURL?.absoluteString ?? "",
            summary: extracted.summary ?? "",
            category: extracted.category,
            missingFields: extracted.missingFields,
            notes: extracted.notes,
            yearWasInferred: extracted.yearWasInferred
        )
    }

    /// Loads an existing event for editing.
    public init(event: SavedEvent) {
        self.init(
            title: event.title,
            start: event.startDate,
            hasEnd: event.endDate != nil,
            end: event.endDate,
            isAllDay: event.isAllDay,
            venue: event.venue ?? "",
            address: event.address ?? "",
            price: event.price ?? "",
            organiser: event.organiser ?? "",
            bookingLink: event.bookingLink ?? "",
            summary: event.summary ?? "",
            category: event.category
        )
    }

    /// Why the draft cannot be saved yet, or `nil` when it can.
    public var validationMessage: String? {
        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Add a title to save this event."
        }
        if hasEnd, end < start {
            return "The end is before the start."
        }
        if !bookingLink.trimmed.isEmpty, LinkDetector.webURL(from: bookingLink) == nil {
            return "The booking link does not look like a web address."
        }
        return nil
    }

    public var canSave: Bool { validationMessage == nil }

    public func makeEvent(source: CaptureSource, posterImage: Data?, now: Date = .now) -> SavedEvent {
        let event = SavedEvent(title: title.trimmed, startDate: start, category: category, source: source, createdAt: now, posterImage: posterImage)
        apply(to: event)
        return event
    }

    public func apply(to event: SavedEvent) {
        event.title = title.trimmed
        event.startDate = start
        event.endDate = hasEnd ? end : nil
        event.isAllDay = isAllDay
        event.venue = venue.trimmed.nilIfEmpty
        event.address = address.trimmed.nilIfEmpty
        event.price = price.trimmed.nilIfEmpty
        event.organiser = organiser.trimmed.nilIfEmpty
        event.bookingLink = LinkDetector.webURL(from: bookingLink)?.absoluteString
        event.summary = summary.trimmed.nilIfEmpty
        event.category = category
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
