import CoreGraphics
import CoreText
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import NoticeboardKit

@Suite("On-device extractor")
struct OnDeviceEventExtractorTests {
    let extractor = OnDeviceEventExtractor()

    @Test func readsTextAndLabelsTheResult() async throws {
        let event = try await extractor.extract(
            from: .text("Riverside night market\nFriday 18 December, 5.30pm\nFree entry"),
            context: TestSupport.context
        )
        #expect(event.title == "Riverside night market")
        #expect(event.start == TestSupport.date(2026, 12, 18, 17, 30))
        #expect(event.notes == [OnDeviceEventExtractor.offlineNote])
    }

    @Test func usesThePageAsTheLinkWhenNoneIsGiven() async throws {
        let url = URL(string: "https://example.com/quiz")!
        let event = try await extractor.extract(
            from: .webPage(url: url, text: "Quiz night\n9 January 8pm"),
            context: TestSupport.context
        )
        #expect(event.bookingURL == url)
    }

    @Test func rejectsEmptyInput() async {
        await #expect(throws: ExtractionError.emptyInput) {
            try await extractor.extract(from: .text("  "), context: TestSupport.context)
        }
    }

    @Test func aTitleAloneIsNotAnEvent() async {
        await #expect(throws: ExtractionError.noEventFound) {
            try await extractor.extract(from: .text("Happy birthday Sam"), context: TestSupport.context)
        }
    }

    @Test func rejectsDataThatIsNotAnImage() async {
        await #expect(throws: ExtractionError.self) {
            try await extractor.extract(from: .image(jpeg: Data("not an image".utf8)), context: TestSupport.context)
        }
    }

    @Test func readsAPosterImageWithVision() async throws {
        let jpeg = try Self.renderPoster(lines: [
            ("Winter Voices", 96),
            ("Saturday 12 December 7pm", 48),
            ("Tickets \u{00A3}8", 48)
        ])
        let event = try await extractor.extract(from: .image(jpeg: jpeg), context: TestSupport.context)
        #expect(event.title == "Winter Voices")
        #expect(event.start == TestSupport.date(2026, 12, 12, 19, 0))
        #expect(event.price == "Tickets \u{00A3}8")
        #expect(event.notes == [OnDeviceEventExtractor.offlineNote])
    }

    /// Draws black lines of text on white, top to bottom, and returns a JPEG.
    static func renderPoster(lines: [(String, CGFloat)]) throws -> Data {
        let width = 1200, height = 1600
        let space = CGColorSpaceCreateDeviceRGB()
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))

        var y = CGFloat(height) - 200
        for (text, size) in lines {
            let font = CTFontCreateWithName("Helvetica-Bold" as CFString, size, nil)
            let attributes: [NSAttributedString.Key: Any] = [
                NSAttributedString.Key(kCTFontAttributeName as String): font,
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(red: 0, green: 0, blue: 0, alpha: 1)
            ]
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
            context.textPosition = CGPoint(x: 80, y: y)
            CTLineDraw(line, context)
            y -= size * 2
        }

        let image = try #require(context.makeImage())
        let data = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        #expect(CGImageDestinationFinalize(destination))
        return data as Data
    }
}

@Suite("Fallback extractor")
struct FallbackEventExtractorTests {
    struct Failing: EventExtractor {
        let error: ExtractionError
        func extract(from source: ExtractionSource, context: ExtractionContext) async throws -> ExtractedEvent {
            throw error
        }
    }

    struct Fixed: EventExtractor {
        let title: String
        func extract(from source: ExtractionSource, context: ExtractionContext) async throws -> ExtractedEvent {
            ExtractedEvent(title: title)
        }
    }

    @Test func usesThePrimaryWhenItWorks() async throws {
        let extractor = FallbackEventExtractor(primary: Fixed(title: "Claude"), fallback: Fixed(title: "Device"))
        let event = try await extractor.extract(from: .text("x"), context: TestSupport.context)
        #expect(event.title == "Claude")
    }

    @Test func fallsBackWhenOffline() async throws {
        let extractor = FallbackEventExtractor(primary: Failing(error: .network("Offline")), fallback: Fixed(title: "Device"))
        let event = try await extractor.extract(from: .text("x"), context: TestSupport.context)
        #expect(event.title == "Device")
    }

    @Test(arguments: [ExtractionError.invalidAPIKey, .refused(category: nil, explanation: nil), .overloaded])
    func passesOtherErrorsOn(error: ExtractionError) async {
        let extractor = FallbackEventExtractor(primary: Failing(error: error), fallback: Fixed(title: "Device"))
        await #expect(throws: error) {
            try await extractor.extract(from: .text("x"), context: TestSupport.context)
        }
    }
}
