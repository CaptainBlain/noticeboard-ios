import Foundation

/// Returns believable sample events so the app can be explored without an API key.
///
/// Results are deterministic: the same input and reference date always give the same event,
/// and dates are placed a little after the reference date so samples always land in Upcoming.
public struct DemoEventExtractor: EventExtractor {
    public static let demoNote = "Demo mode: this is sample data. Add your Claude API key in Settings to read real posters."

    private let delay: Duration

    public init(delay: Duration = .milliseconds(1800)) {
        self.delay = delay
    }

    public func extract(from source: ExtractionSource, context: ExtractionContext) async throws -> ExtractedEvent {
        guard !source.isEmpty else { throw ExtractionError.emptyInput }
        if delay > .zero { try await Task.sleep(for: delay) }
        let sample = Self.samples[Self.index(for: source, count: Self.samples.count)]
        return sample.event(context: context)
    }

    /// A stable index derived from the input bytes. `Hasher` is seeded per launch, so it is not used here.
    static func index(for source: ExtractionSource, count: Int) -> Int {
        let bytes: Data
        switch source {
        case .image(let jpeg): bytes = jpeg
        case .text(let text): bytes = Data(text.utf8)
        case .webPage(let url, _): bytes = Data(url.absoluteString.utf8)
        }
        var total = 0
        for byte in bytes.prefix(4096) { total = (total &* 31 &+ Int(byte)) & 0x7fff_ffff }
        return total % count
    }

    struct Sample: Sendable {
        let title: String
        let daysAhead: Int
        let hour: Int
        let minute: Int
        let durationMinutes: Int?
        let venue: String?
        let address: String?
        let price: String?
        let organiser: String?
        let bookingURL: String?
        let summary: String
        let category: EventCategory

        func event(context: ExtractionContext) -> ExtractedEvent {
            let calendar = context.calendar
            let today = calendar.startOfDay(for: context.referenceDate)
            let day = calendar.date(byAdding: .day, value: daysAhead, to: today) ?? today
            let start = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
            let end = durationMinutes.flatMap { calendar.date(byAdding: .minute, value: $0, to: start) }
            return ExtractedEvent(
                title: title,
                start: start,
                end: end,
                isAllDay: false,
                venue: venue,
                address: address,
                price: price,
                organiser: organiser,
                bookingURL: bookingURL.flatMap(URL.init(string:)),
                summary: summary,
                category: category,
                notes: [DemoEventExtractor.demoNote]
            )
        }
    }

    static let samples: [Sample] = [
        Sample(
            title: "Riverside Night Market",
            daysAhead: 4, hour: 17, minute: 30, durationMinutes: 270,
            venue: "Canal Basin", address: "Gas Street, Birmingham B1 2JT",
            price: "Free entry", organiser: "Canal Basin Traders",
            bookingURL: nil,
            summary: "An evening street food and makers market along the towpath, with live acoustic sets from 7pm.",
            category: .food
        ),
        Sample(
            title: "Winter Voices: Community Choir Concert",
            daysAhead: 9, hour: 19, minute: 0, durationMinutes: 120,
            venue: "St Martin's Parish Hall", address: nil,
            price: "8 pounds, under 16s free", organiser: nil,
            bookingURL: "https://example.com/winter-voices",
            summary: "A seasonal concert of carols and folk songs, with mince pies in the interval.",
            category: .music
        ),
        Sample(
            title: "Pottery Taster Evening",
            daysAhead: 6, hour: 18, minute: 30, durationMinutes: nil,
            venue: "The Kiln Room", address: "14 Mill Lane, Bath BA1 1AA",
            price: "35 pounds including materials", organiser: "The Kiln Room",
            bookingURL: "https://example.com/kiln-taster",
            summary: "A beginners' session on the wheel. Pieces are glazed and ready to collect two weeks later.",
            category: .arts
        ),
        Sample(
            title: "Saturday Park Clean Up",
            daysAhead: 3, hour: 10, minute: 0, durationMinutes: 150,
            venue: "Victoria Park bandstand", address: nil,
            price: "Free", organiser: "Friends of Victoria Park",
            bookingURL: nil,
            summary: "Volunteers meet at the bandstand. Gloves and litter pickers are provided.",
            category: .community
        )
    ]
}
