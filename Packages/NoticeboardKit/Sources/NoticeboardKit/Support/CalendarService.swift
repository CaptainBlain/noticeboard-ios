import EventKit
import Foundation

/// Adds events to the system calendar.
@MainActor
public protocol CalendarAdding {
    func add(_ event: SavedEvent) async throws -> String
}

public enum CalendarError: Error, Equatable, LocalizedError {
    case accessDenied
    case saveFailed(String)

    public var errorDescription: String? {
        switch self {
        case .accessDenied:
            "Noticeboard does not have permission to add events to your calendar."
        case .saveFailed(let message):
            "The event could not be added to your calendar. \(message)"
        }
    }
}

/// Uses write-only access, the narrowest permission that can add events.
/// Noticeboard never reads the user's existing calendar.
@MainActor
public final class EventKitCalendarService: CalendarAdding {
    private let store = EKEventStore()

    public init() {}

    public func add(_ event: SavedEvent) async throws -> String {
        try await requestAccess()

        let calendarEvent = EKEvent(eventStore: store)
        calendarEvent.title = event.title
        calendarEvent.startDate = event.startDate
        calendarEvent.endDate = event.endDate ?? (event.isAllDay ? event.startDate : event.startDate.addingTimeInterval(60 * 60))
        calendarEvent.isAllDay = event.isAllDay
        calendarEvent.location = event.locationQuery
        calendarEvent.url = event.bookingURL
        calendarEvent.notes = [event.summary, event.price.map { "Price: \($0)" }, event.organiser.map { "Organiser: \($0)" }]
            .compactMap { $0 }
            .joined(separator: "\n")
        calendarEvent.calendar = store.defaultCalendarForNewEvents

        do {
            try store.save(calendarEvent, span: .thisEvent, commit: true)
        } catch {
            throw CalendarError.saveFailed(error.localizedDescription)
        }
        return calendarEvent.eventIdentifier ?? UUID().uuidString
    }

    private func requestAccess() async throws {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .writeOnly, .fullAccess:
            return
        case .notDetermined:
            let granted = try await store.requestWriteOnlyAccessToEvents()
            if !granted { throw CalendarError.accessDenied }
        default:
            throw CalendarError.accessDenied
        }
    }
}
