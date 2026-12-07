import Foundation
import Testing
@testable import NoticeboardKit

@Suite("Poster text parser")
struct PosterTextParserTests {
    let parser = PosterTextParser(context: TestSupport.context)

    @Test func readsATypicalPoster() {
        let event = parser.parse([
            RecognisedLine("ST MARTIN'S PARISH HALL PRESENTS", prominence: 0.03),
            RecognisedLine("WINTER VOICES", prominence: 0.09),
            RecognisedLine("COMMUNITY CHOIR", prominence: 0.085),
            RecognisedLine("Saturday 12th December, 7pm to 9.30pm", prominence: 0.04),
            RecognisedLine("St Martin's Parish Hall, 4 Church Road, Leeds LS6 2AB", prominence: 0.03),
            RecognisedLine("Tickets \u{00A3}8, under 16s free", prominence: 0.03),
            RecognisedLine("www.example.com/winter-voices", prominence: 0.025)
        ])
        #expect(event.title == "Winter Voices Community Choir")
        #expect(event.start == TestSupport.date(2026, 12, 12, 19, 0))
        #expect(event.end == TestSupport.date(2026, 12, 12, 21, 30))
        #expect(event.yearWasInferred)
        #expect(event.venue == "St Martin's Parish Hall")
        #expect(event.address == "4 Church Road, Leeds LS6 2AB")
        #expect(event.price == "Tickets \u{00A3}8, under 16s free")
        #expect(event.bookingURL?.host() == "www.example.com")
        #expect(event.summary == nil)
        #expect(event.organiser == nil)
        #expect(event.category == .other)
    }

    @Test func readsPastedTextInOrder() {
        let event = parser.parse(text: """
        Pottery taster evening
        Thursday 14 January 2027
        18:30 - 20:30
        The Kiln Room
        14 Mill Lane, Bath BA1 1AA
        \u{00A3}35 including materials
        Book at https://example.com/kiln-taster
        """)
        #expect(event.title == "Pottery taster evening")
        #expect(event.start == TestSupport.date(2027, 1, 14, 18, 30))
        #expect(event.end == TestSupport.date(2027, 1, 14, 20, 30))
        #expect(event.yearWasInferred == false)
        #expect(event.venue == "The Kiln Room")
        #expect(event.address == "14 Mill Lane, Bath BA1 1AA")
        #expect(event.price == "\u{00A3}35 including materials")
        #expect(event.bookingURL == URL(string: "https://example.com/kiln-taster"))
    }

    @Test(arguments: [
        ("Sat 9 Jan, 7-10pm", 19, 0, 22, 0),
        ("9th January 11am-2pm", 11, 0, 14, 0),
        ("January 9th 7.30pm", 19, 30, nil, nil),
        ("09/01 19:45", 19, 45, nil, nil),
        ("9 Jan from noon", 12, 0, nil, nil)
    ] as [(String, Int, Int, Int?, Int?)])
    func readsDateAndTimeStyles(line: String, startHour: Int, startMinute: Int, endHour: Int?, endMinute: Int?) {
        let event = parser.parse(text: "Quiz night\n\(line)\nThe Red Lion")
        #expect(event.start == TestSupport.date(2027, 1, 9, startHour, startMinute))
        if let endHour, let endMinute {
            #expect(event.end == TestSupport.date(2027, 1, 9, endHour, endMinute))
        } else {
            #expect(event.end == nil)
        }
    }

    @Test func readsBritishNumericDatesDayFirst() {
        let event = parser.parse(text: "Jumble sale\n03/04/2027\n\u{00A3}1 entry")
        #expect(event.start == TestSupport.date(2027, 4, 3))
        #expect(event.isAllDay)
    }

    @Test func takesTheTimeFromItsOwnLine() {
        let event = parser.parse(text: "Night market\nFriday 18 December\nDoors 5.30pm\nCanal Basin")
        #expect(event.start == TestSupport.date(2026, 12, 18, 17, 30))
        #expect(event.title == "Night market")
    }

    @Test func readsAVenueAfterAt() {
        let event = parser.parse(text: "Book swap\nat The Corner Cafe\n5 March")
        #expect(event.venue == "The Corner Cafe")
        #expect(event.title == "Book swap")
    }

    @Test func freeInATitleIsNotAPrice() {
        let event = parser.parse(text: "Free Jazz Night\n20 December\nFree entry")
        #expect(event.title == "Free Jazz Night")
        #expect(event.price == "Free entry")
    }

    @Test func doesNotGuessMissingFields() {
        let event = parser.parse(text: "Coffee morning\nVillage Hall")
        #expect(event.start == nil)
        #expect(event.end == nil)
        #expect(event.price == nil)
        #expect(event.address == nil)
        #expect(event.bookingURL == nil)
    }

    @Test func ignoresImpossibleDates() {
        let event = parser.parse(text: "Talk\n31/13/2027")
        #expect(event.start == nil)
    }

    @Test func softensCapitalsOnlyWhenAllCapitals() {
        #expect(PosterTextParser.softenCapitals("SATURDAY PARK CLEAN UP") == "Saturday Park Clean Up")
        #expect(PosterTextParser.softenCapitals("BBC Proms") == "BBC Proms")
        #expect(PosterTextParser.softenCapitals("DJ") == "DJ")
    }
}
