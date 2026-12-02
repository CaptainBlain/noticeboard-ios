import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import NoticeboardKit

@Suite("Links and web pages")
struct LinkAndWebTests {
    @Test func detectsASingleLink() {
        #expect(LinkDetector.singleLink(in: "  https://example.com/event?id=4 \n") == URL(string: "https://example.com/event?id=4"))
        #expect(LinkDetector.singleLink(in: "www.example.org/gig") == URL(string: "https://www.example.org/gig"))
        #expect(LinkDetector.singleLink(in: "Gig on Friday https://example.com") == nil)
        #expect(LinkDetector.singleLink(in: "hello") == nil)
        #expect(LinkDetector.webURL(from: "ftp://example.com") == nil)
    }

    @Test func reducesHTMLToReadableText() {
        let html = """
        <html><head><title>Open Day &amp; Fair</title>
        <meta property="og:description" content="Saturday 10am at the hall">
        <style>body { color: red }</style><script>var x = 1;</script></head>
        <body><h1>Open Day</h1><p>Tickets &pound;5</p><!-- hidden --></body></html>
        """
        let text = WebPageReader.readableText(fromHTML: html)
        #expect(text.contains("Title: Open Day & Fair"))
        #expect(text.contains("og:description: Saturday 10am at the hall"))
        #expect(text.contains("Tickets \u{00A3}5"))
        #expect(!text.contains("var x"))
        #expect(!text.contains("color: red"))
        #expect(!text.contains("hidden"))
    }
}

@Suite("Image preparation")
struct ImagePreparerTests {
    private func makePNG(width: Int, height: Int) throws -> Data {
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(CGColor(red: 0.8, green: 0.3, blue: 0.2, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try #require(context.makeImage())
        let data = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        #expect(CGImageDestinationFinalize(destination))
        return data as Data
    }

    @Test func downscalesLargeImagesToJPEG() throws {
        let prepared = try ImagePreparer.prepare(try makePNG(width: 4000, height: 3000))
        #expect(prepared.prefix(2) == Data([0xFF, 0xD8]))
        let source = try #require(CGImageSourceCreateWithData(prepared as CFData, nil))
        let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        let width = properties[kCGImagePropertyPixelWidth] as? Int ?? 0
        let height = properties[kCGImagePropertyPixelHeight] as? Int ?? 0
        #expect(max(width, height) == ImagePreparer.maxPixelLength)
        #expect(prepared.count <= ImagePreparer.maxBytes)
    }

    @Test func rejectsDataThatIsNotAnImage() {
        #expect(throws: ImagePreparer.Failure.unreadableImage) {
            try ImagePreparer.prepare(Data("not an image".utf8))
        }
    }
}

@Suite("Board, drafts and formatting")
struct BoardAndDraftTests {
    struct Item: BoardSchedulable, Equatable {
        let name: String
        let startDate: Date
        let endDate: Date?
        let isAllDay: Bool
    }

    @Test func splitsIntoUpcomingAndPast() {
        let now = TestSupport.referenceDate
        let items = [
            Item(name: "later", startDate: TestSupport.date(2026, 12, 20, 19), endDate: nil, isAllDay: false),
            Item(name: "soon", startDate: TestSupport.date(2026, 12, 3, 9), endDate: nil, isAllDay: false),
            Item(name: "running", startDate: TestSupport.date(2026, 12, 1, 9), endDate: TestSupport.date(2026, 12, 4), isAllDay: true),
            Item(name: "this morning", startDate: TestSupport.date(2026, 12, 2, 8), endDate: nil, isAllDay: false),
            Item(name: "last week", startDate: TestSupport.date(2026, 11, 25, 19), endDate: nil, isAllDay: false),
            Item(name: "last month", startDate: TestSupport.date(2026, 11, 1, 19), endDate: TestSupport.date(2026, 11, 1, 21), isAllDay: false)
        ]
        let (upcoming, past) = BoardSections.split(items, now: now, calendar: TestSupport.calendar)
        #expect(upcoming.map(\.name) == ["running", "this morning", "soon", "later"])
        #expect(past.map(\.name) == ["last week", "last month"])
    }

    @Test func draftPrefillsAndFlagsMissingStart() {
        let extracted = ExtractedEvent(title: "Talk", venue: "Library", category: .learning)
        let draft = EventDraft(extracted: extracted, now: TestSupport.referenceDate, calendar: TestSupport.calendar)
        #expect(draft.title == "Talk")
        #expect(draft.start == TestSupport.date(2026, 12, 2, 11))
        #expect(draft.missingFields.contains(.start))
        #expect(draft.hasEnd == false)
        #expect(draft.canSave)
    }

    @Test func draftValidation() {
        var draft = EventDraft(start: TestSupport.referenceDate)
        #expect(draft.validationMessage == "Add a title to save this event.")
        draft.title = "Gig"
        draft.hasEnd = true
        draft.end = TestSupport.referenceDate.addingTimeInterval(-60)
        #expect(draft.validationMessage == "The end is before the start.")
        draft.hasEnd = false
        draft.bookingLink = "not a link"
        #expect(draft.validationMessage == "The booking link does not look like a web address.")
        draft.bookingLink = "example.com/tickets"
        #expect(draft.canSave)
    }

    @Test func draftRoundTripsThroughSavedEvent() {
        var draft = EventDraft(title: " Gig ", start: TestSupport.date(2027, 1, 1, 20), venue: "Hall", bookingLink: "example.com/t", category: .music)
        draft.hasEnd = true
        draft.end = TestSupport.date(2027, 1, 1, 23)
        let event = draft.makeEvent(source: .photo, posterImage: Data([1, 2, 3]))
        #expect(event.title == "Gig")
        #expect(event.endDate == TestSupport.date(2027, 1, 1, 23))
        #expect(event.address == nil)
        #expect(event.bookingLink == "https://example.com/t")
        #expect(event.category == .music)
        #expect(event.source == .photo)

        let reloaded = EventDraft(event: event)
        #expect(reloaded.title == "Gig")
        #expect(reloaded.hasEnd)
        #expect(reloaded.venue == "Hall")
    }

    @Test func scheduleTextUsesWordsNotDashes() {
        let formatting = EventFormatting(calendar: TestSupport.calendar, locale: Locale(identifier: "en_GB"))
        let text = formatting.schedule(start: TestSupport.date(2027, 1, 16, 19, 30), end: TestSupport.date(2027, 1, 16, 23), isAllDay: false)
        #expect(text.contains(" to "))
        #expect(text.contains("19:30"))
        #expect(!text.contains("\u{2013}") && !text.contains("\u{2014}"))
        #expect(formatting.schedule(start: TestSupport.date(2027, 1, 16), end: nil, isAllDay: true).hasSuffix("all day"))
        #expect(formatting.dayNumber(TestSupport.date(2027, 1, 16)) == "16")
    }
}
