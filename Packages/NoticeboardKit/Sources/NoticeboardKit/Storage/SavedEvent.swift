import Foundation
import SwiftData

/// An event on the user's board.
@Model
public final class SavedEvent {
    public var id: UUID
    public var title: String
    public var startDate: Date
    public var endDate: Date?
    public var isAllDay: Bool
    public var venue: String?
    public var address: String?
    public var price: String?
    public var organiser: String?
    public var bookingLink: String?
    public var summary: String?
    public var categoryRaw: String
    public var sourceRaw: String
    public var createdAt: Date
    /// Set once the event has been added to the system calendar.
    public var calendarEventIdentifier: String?
    /// The prepared JPEG of the poster, kept outside the database file.
    @Attribute(.externalStorage) public var posterImage: Data?

    public init(
        id: UUID = UUID(),
        title: String,
        startDate: Date,
        endDate: Date? = nil,
        isAllDay: Bool = false,
        venue: String? = nil,
        address: String? = nil,
        price: String? = nil,
        organiser: String? = nil,
        bookingLink: String? = nil,
        summary: String? = nil,
        category: EventCategory = .other,
        source: CaptureSource = .text,
        createdAt: Date = .now,
        posterImage: Data? = nil
    ) {
        self.id = id
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.isAllDay = isAllDay
        self.venue = venue
        self.address = address
        self.price = price
        self.organiser = organiser
        self.bookingLink = bookingLink
        self.summary = summary
        self.categoryRaw = category.rawValue
        self.sourceRaw = source.rawValue
        self.createdAt = createdAt
        self.posterImage = posterImage
    }

    public var category: EventCategory {
        get { EventCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }

    public var source: CaptureSource {
        CaptureSource(rawValue: sourceRaw) ?? .text
    }

    public var bookingURL: URL? {
        bookingLink.flatMap(LinkDetector.webURL(from:))
    }

    /// The best text to search the map for.
    public var locationQuery: String? {
        let parts = [venue, address].compactMap { $0?.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }
}

/// How an event reached the board.
public enum CaptureSource: String, Codable, Sendable {
    case photo
    case camera
    case text
    case link
}

extension SavedEvent: BoardSchedulable {}
