import Foundation
import Testing
@testable import NoticeboardKit

@Suite("Demo extractor")
struct DemoEventExtractorTests {
    let extractor = DemoEventExtractor(delay: .zero)

    @Test func sameInputGivesSameEvent() async throws {
        let first = try await extractor.extract(from: .text("Jumble sale"), context: TestSupport.context)
        let second = try await extractor.extract(from: .text("Jumble sale"), context: TestSupport.context)
        #expect(first == second)
    }

    @Test func everySampleIsCompleteAndUpcoming() {
        for sample in DemoEventExtractor.samples {
            let event = sample.event(context: TestSupport.context)
            #expect(event.title?.isEmpty == false)
            let start = event.start
            #expect(start.map { $0 > TestSupport.referenceDate } == true)
            if let end = event.end, let start { #expect(end > start) }
            #expect(event.notes == [DemoEventExtractor.demoNote])
        }
    }

    @Test func differentInputsCoverDifferentSamples() async throws {
        var titles = Set<String>()
        for text in ["a", "b", "c", "d", "e", "f", "g", "h", "Choir", "Market"] {
            let event = try await extractor.extract(from: .text(text), context: TestSupport.context)
            titles.insert(event.title ?? "")
        }
        #expect(titles.count > 1)
    }

    @Test func emptyInputIsRejected() async {
        await #expect(throws: ExtractionError.emptyInput) {
            try await extractor.extract(from: .text(" "), context: TestSupport.context)
        }
    }
}
