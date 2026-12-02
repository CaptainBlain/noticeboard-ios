import Foundation

/// Anything with a schedule that can be placed on the board.
public protocol BoardSchedulable {
    var startDate: Date { get }
    var endDate: Date? { get }
    var isAllDay: Bool { get }
}

/// Splits events into Upcoming (soonest first) and Past (most recent first).
public enum BoardSections {
    /// An event stays upcoming until it ends. Without an end it stays upcoming for the rest of its start day.
    public static func isUpcoming(_ item: some BoardSchedulable, now: Date, calendar: Calendar) -> Bool {
        if let end = item.endDate { return end >= now }
        if item.startDate >= now { return true }
        guard let endOfDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: item.startDate)) else {
            return false
        }
        return endOfDay > now
    }

    public static func split<Item: BoardSchedulable>(_ items: [Item], now: Date, calendar: Calendar = .current) -> (upcoming: [Item], past: [Item]) {
        var upcoming: [Item] = []
        var past: [Item] = []
        for item in items {
            if isUpcoming(item, now: now, calendar: calendar) {
                upcoming.append(item)
            } else {
                past.append(item)
            }
        }
        upcoming.sort { $0.startDate < $1.startDate }
        past.sort { $0.startDate > $1.startDate }
        return (upcoming, past)
    }
}
