import Foundation
import Testing
@testable import NoticeboardKit

/// Real calls to the Claude API. Skipped unless `NOTICEBOARD_LIVE_API_KEY` is set, so CI and
/// normal runs stay offline. Run with:
/// `NOTICEBOARD_LIVE_API_KEY=... swift test --filter LiveClaudeTests`
@Suite("Live Claude extraction", .enabled(if: ProcessInfo.processInfo.environment["NOTICEBOARD_LIVE_API_KEY"] != nil))
struct LiveClaudeTests {
    let extractor = ClaudeEventExtractor(apiKey: ProcessInfo.processInfo.environment["NOTICEBOARD_LIVE_API_KEY"] ?? "")

    /// 2 December 2026, Europe/London, so "Saturday 5 December" resolves to 2026.
    let context: ExtractionContext = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/London")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 9))!
        return ExtractionContext(locale: Locale(identifier: "en_GB"), timeZone: calendar.timeZone, referenceDate: now)
    }()

    func londonComponents(_ date: Date?) -> DateComponents? {
        guard let date else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/London")!
        return calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
    }

    @Test func readsAPosterPhoto() async throws {
        let jpeg = try TestSupport.fixture("live/poster.jpg")
        let event = try await extractor.extract(from: .image(jpeg: jpeg), context: context)
        print("LIVE poster:", event)
        #expect(event.title?.localizedCaseInsensitiveContains("Harbour Lights") == true)
        let start = londonComponents(event.start)
        #expect(start?.year == 2026)
        #expect(start?.month == 12)
        #expect(start?.day == 5)
        #expect(start?.hour == 19)
        #expect(start?.minute == 30)
        #expect(event.venue?.localizedCaseInsensitiveContains("Net Loft") == true)
        #expect(event.price?.contains("12") == true)
        #expect(event.category == .music)
    }

    @Test func readsAPastedMessage() async throws {
        let message = """
        Hi all! Reminder that the Kings Heath litter pick is on Sunday 13th Dec, meet 10am at the \
        York Road car park. Gloves and bags provided, should be done by 12. Free, just turn up. \
        Organised by Kings Heath Neighbours.
        """
        let event = try await extractor.extract(from: .text(message), context: context)
        print("LIVE message:", event)
        #expect(event.title != nil)
        let start = londonComponents(event.start)
        #expect(start?.month == 12)
        #expect(start?.day == 13)
        #expect(start?.hour == 10)
        #expect(event.venue?.localizedCaseInsensitiveContains("York Road") == true)
        #expect(event.bookingURL == nil)
    }
}
