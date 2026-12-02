import Foundation
import Testing
@testable import NoticeboardKit

@Suite("Claude response parsing")
struct ResponseParserTests {
    let parser = ClaudeResponseParser(context: TestSupport.context)

    @Test func parsesSuccessfulToolCall() throws {
        let event = try parser.parse(try TestSupport.fixture("success.json"))
        #expect(event.title == "Harbour Lights Folk Night")
        #expect(event.start == TestSupport.date(2027, 1, 16, 19, 30))
        #expect(event.end == TestSupport.date(2027, 1, 16, 23, 0))
        #expect(event.isAllDay == false)
        #expect(event.venue == "The Net Loft")
        #expect(event.address == "Quay Street, Whitby YO21 3PU")
        #expect(event.organiser == "Whitby Folk Collective")
        #expect(event.bookingURL == URL(string: "https://example.com/harbour-lights"))
        #expect(event.category == .music)
        #expect(event.notes.isEmpty)
        #expect(event.yearWasInferred == false)
        #expect(event.missingFields.isEmpty)
    }

    @Test func yearlessDateBecomesNextOccurrence() throws {
        let event = try parser.parse(try TestSupport.fixture("success_yearless.json"))
        #expect(event.start == TestSupport.date(2027, 3, 14))
        #expect(event.isAllDay)
        #expect(event.yearWasInferred)
        #expect(event.notes == ["The year is not shown on the flyer."])
        #expect(event.missingFields.isSuperset(of: [.address, .organiser, .bookingLink, .end]))
    }

    @Test func missingAndBlankFieldsBecomeNil() throws {
        let event = try parser.parse(try TestSupport.fixture("missing_fields.json"))
        #expect(event.title == "Quiz Night")
        #expect(event.start == TestSupport.date(2027, 2, 5))
        #expect(event.venue == nil)
        #expect(event.price == nil)
        #expect(event.category == .other)
        #expect(event.missingFields.contains(.venue))
        #expect(event.missingFields.contains(.price))
    }

    @Test func refusalIsReportedWithCategory() throws {
        #expect(throws: ExtractionError.refused(category: "general_harms", explanation: "The request was declined by a safety classifier.")) {
            try parser.parse(try TestSupport.fixture("refusal.json"))
        }
    }

    @Test func malformedJSONIsReported() throws {
        let data = try TestSupport.fixture("malformed.txt")
        #expect(throws: ExtractionError.malformedResponse("The response was not valid JSON.")) {
            try parser.parse(data)
        }
    }

    @Test func nonEventIsReported() throws {
        #expect(throws: ExtractionError.noEventFound) {
            try parser.parse(try TestSupport.fixture("not_an_event.json"))
        }
    }

    @Test func replyWithoutToolCallIsReported() throws {
        #expect(throws: ExtractionError.malformedResponse("The model did not call record_event.")) {
            try parser.parse(try TestSupport.fixture("no_tool_call.json"))
        }
    }

    @Test func truncatedReplyIsReported() throws {
        #expect(throws: ExtractionError.truncated) {
            try parser.parse(try TestSupport.fixture("max_tokens.json"))
        }
    }

    @Test func rateLimitReadsRetryAfterSeconds() throws {
        let response = TestSupport.httpResponse(status: 429, headers: ["retry-after": "12"])
        let error = ClaudeResponseParser.error(for: response, data: try TestSupport.fixture("rate_limit_error.json"))
        #expect(error == .rateLimited(retryAfter: 12))
    }

    @Test func rateLimitWithoutHeaderHasNoDelay() throws {
        let error = ClaudeResponseParser.error(for: TestSupport.httpResponse(status: 429), data: Data())
        #expect(error == .rateLimited(retryAfter: nil))
    }

    @Test(arguments: [
        (401, ExtractionError.invalidAPIKey),
        (529, ExtractionError.overloaded),
        (400, ExtractionError.badRequest(message: "Overloaded")),
        (500, ExtractionError.server(status: 500, message: "Overloaded"))
    ])
    func mapsStatusCodes(status: Int, expected: ExtractionError) throws {
        let error = ClaudeResponseParser.error(for: TestSupport.httpResponse(status: status), data: try TestSupport.fixture("overloaded_error.json"))
        #expect(error == expected)
    }

    @Test func errorsHaveFriendlyText() {
        let all: [ExtractionError] = [.emptyInput, .invalidAPIKey, .rateLimited(retryAfter: 3), .overloaded, .refused(category: nil, explanation: nil), .noEventFound, .truncated, .network("Offline")]
        for error in all {
            #expect(error.errorDescription?.isEmpty == false)
            #expect(error.recoverySuggestion?.isEmpty == false)
        }
    }
}
