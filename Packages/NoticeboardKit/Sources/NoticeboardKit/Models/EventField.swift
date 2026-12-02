import Foundation

/// The user-facing fields of an event, used to flag which ones the source did not contain.
public enum EventField: String, CaseIterable, Codable, Sendable, Hashable {
    case title
    case start
    case end
    case venue
    case address
    case price
    case organiser
    case bookingLink
    case summary

    public var displayName: String {
        switch self {
        case .title: "Title"
        case .start: "Start"
        case .end: "End"
        case .venue: "Venue"
        case .address: "Address"
        case .price: "Price"
        case .organiser: "Organiser"
        case .bookingLink: "Booking link"
        case .summary: "Summary"
        }
    }
}
