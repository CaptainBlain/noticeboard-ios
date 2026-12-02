import NoticeboardKit
import SwiftData
import SwiftUI
import UIKit

/// Sample content for previews and screenshot runs.
@MainActor
enum PreviewData {
    static let container: ModelContainer = {
        let container = try! ModelContainer(for: SavedEvent.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        for event in events + pastEvents {
            container.mainContext.insert(event)
        }
        return container
    }()

    static let emptyContainer: ModelContainer = {
        try! ModelContainer(for: SavedEvent.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }()

    static func day(_ offset: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: .now)
        let day = calendar.date(byAdding: .day, value: offset, to: start)!
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)!
    }

    // MARK: Upcoming

    static let harbourStart = day(3, 19, 30)
    static let harbourPoster = SamplePosters.folkNight(.init(date: harbourStart, venue: "The Net Loft", town: "Whitby", price: "£12 advance, £15 on the door"))

    static let events: [SavedEvent] = [
        SavedEvent(
            title: "Harbour Lights Folk Night",
            startDate: harbourStart,
            endDate: day(3, 23),
            venue: "The Net Loft",
            address: "Quay Street, Whitby YO21 3PU",
            price: "£12 advance, £15 on the door",
            organiser: "Whitby Folk Collective",
            bookingLink: "https://example.com/harbour-lights",
            summary: "An evening of traditional and new folk music with three local acts, upstairs in the old net loft overlooking the harbour.",
            category: .music,
            source: .photo,
            posterImage: harbourPoster
        ),
        SavedEvent(
            title: "Riverside Night Market",
            startDate: day(5, 17, 30),
            endDate: day(5, 22),
            venue: "Canal Basin",
            address: "Gas Street, Birmingham B1 2JT",
            price: "Free entry",
            organiser: "Canal Basin Traders",
            summary: "Street food and makers along the towpath, with acoustic sets from 7pm.",
            category: .food,
            source: .camera,
            posterImage: SamplePosters.nightMarket(.init(date: day(5, 17, 30), venue: "Canal Basin", town: "Birmingham", price: "Free entry"))
        ),
        SavedEvent(
            title: "Pottery Taster Evening",
            startDate: day(7, 18, 30),
            endDate: day(7, 21),
            venue: "The Kiln Room",
            address: "14 Mill Lane, Bath BA1 1AA",
            price: "£35 including materials",
            organiser: "The Kiln Room",
            bookingLink: "https://example.com/kiln-taster",
            summary: "A beginners' session on the wheel. Pieces are glazed and ready to collect two weeks later.",
            category: .arts,
            source: .photo,
            posterImage: SamplePosters.potteryClass(.init(date: day(7, 18, 30), venue: "The Kiln Room", town: "Bath", price: "£35 incl. materials"))
        ),
        SavedEvent(
            title: "Victoria Park Clean Up",
            startDate: day(8, 10),
            endDate: day(8, 12, 30),
            venue: "Victoria Park bandstand",
            address: "Grove Road, London E3 5TB",
            price: "Free",
            organiser: "Friends of Victoria Park",
            summary: "Volunteers meet at the bandstand. Gloves, litter pickers and tea are provided.",
            category: .community,
            source: .text
        ),
        SavedEvent(
            title: "Rhyme Time for Under 5s",
            startDate: day(10, 10, 30),
            endDate: day(10, 11, 15),
            venue: "Central Library",
            address: "Calverley Street, Leeds LS1 3AB",
            price: "Free, no booking needed",
            summary: "Songs, rhymes and a story in the children's library.",
            category: .family,
            source: .text
        ),
        SavedEvent(
            title: "Late Night Jazz at The Vaults",
            startDate: day(12, 21),
            endDate: day(13, 1),
            venue: "The Vaults",
            address: "King Street, Bristol BS1 4EF",
            price: "£10 on the door",
            organiser: "Harbourside Jazz Club",
            summary: "A resident trio plays two long sets, with a jam session after midnight.",
            category: .nightlife,
            source: .link,
            posterImage: SamplePosters.jazzNight(.init(date: day(12, 21), venue: "The Vaults", town: "Bristol", price: "£10 on the door"))
        )
    ]

    // MARK: Past

    static let pastEvents: [SavedEvent] = [
        SavedEvent(
            title: "Heaton Park 10k",
            startDate: day(-9, 9),
            venue: "Heaton Park",
            address: "Middleton Road, Manchester M25 2SW",
            price: "£18 entry",
            category: .sport,
            source: .link
        ),
        SavedEvent(
            title: "Sourdough for Beginners",
            startDate: day(-21, 14),
            endDate: day(-21, 17),
            venue: "The Bakehouse School",
            address: "Byres Road, Glasgow G12 8TB",
            price: "£45",
            category: .learning,
            source: .text
        )
    ]

    static var pastEvent: SavedEvent { pastEvents[0] }

    // MARK: Extraction

    /// What the sample folk night poster reads as. Some fields are left empty on purpose
    /// to show the review screen's hints.
    static var extracted: ExtractedEvent {
        ExtractedEvent(
            title: "Harbour Lights Folk Night",
            start: harbourStart,
            end: nil,
            venue: "The Net Loft",
            address: nil,
            price: "£12 advance, £15 on the door",
            organiser: nil,
            bookingURL: nil,
            summary: "An evening of folk music at The Net Loft in Whitby.",
            category: .music,
            notes: ["No finish time is shown on the poster."],
            yearWasInferred: true
        )
    }

    static var posterJPEG: Data { harbourPoster }
}
