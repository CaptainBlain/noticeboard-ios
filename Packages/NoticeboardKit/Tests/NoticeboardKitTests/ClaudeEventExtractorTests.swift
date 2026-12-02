import Foundation
import Testing
@testable import NoticeboardKit

/// End to end through URLSession with a stubbed URLProtocol. Serialised because the stub is shared.
@Suite("Claude extractor over a stubbed network", .serialized)
struct ClaudeEventExtractorTests {
    private func makeExtractor(recorder: SleepRecorder, configuration: ClaudeConfiguration = ClaudeConfiguration()) -> ClaudeEventExtractor {
        ClaudeEventExtractor(apiKey: "sk-ant-test", configuration: configuration, session: StubURLProtocol.makeSession(), sleep: recorder.sleeper)
    }

    @Test func successfulExtractionSendsOneWellFormedRequest() async throws {
        let success = try TestSupport.fixture("success.json")
        StubURLProtocol.install { _ in (TestSupport.httpResponse(status: 200), success) }
        let recorder = SleepRecorder()

        let event = try await makeExtractor(recorder: recorder).extract(from: .text("Folk night poster text"), context: TestSupport.context)

        #expect(event.title == "Harbour Lights Folk Night")
        let requests = StubURLProtocol.requests
        #expect(requests.count == 1)
        let request = try #require(requests.first)
        #expect(request.value(forHTTPHeaderField: "x-api-key") == "sk-ant-test")
        #expect(request.value(forHTTPHeaderField: "anthropic-version") == "2023-06-01")
        let body = try JSONDecoder().decode(JSONValue.self, from: try #require(request.httpBody))
        #expect(body["tool_choice"]?["type"] == "auto")
        #expect(recorder.recorded.isEmpty)
    }

    @Test func rateLimitIsRetriedAfterRetryAfter() async throws {
        let success = try TestSupport.fixture("success.json")
        let limited = try TestSupport.fixture("rate_limit_error.json")
        let counter = Counter()
        StubURLProtocol.install { _ in
            counter.increment() == 1
                ? (TestSupport.httpResponse(status: 429, headers: ["retry-after": "3"]), limited)
                : (TestSupport.httpResponse(status: 200), success)
        }
        let recorder = SleepRecorder()

        let event = try await makeExtractor(recorder: recorder).extract(from: .text("x"), context: TestSupport.context)

        #expect(event.title == "Harbour Lights Folk Night")
        #expect(StubURLProtocol.requests.count == 2)
        #expect(recorder.recorded == [3])
    }

    @Test func longRetryAfterIsReportedNotWaitedFor() async throws {
        let limited = try TestSupport.fixture("rate_limit_error.json")
        StubURLProtocol.install { _ in (TestSupport.httpResponse(status: 429, headers: ["retry-after": "60"]), limited) }
        let recorder = SleepRecorder()

        await #expect(throws: ExtractionError.rateLimited(retryAfter: 60)) {
            try await makeExtractor(recorder: recorder).extract(from: .text("x"), context: TestSupport.context)
        }
        #expect(StubURLProtocol.requests.count == 1)
        #expect(recorder.recorded.isEmpty)
    }

    @Test func persistentRateLimitGivesUpAfterMaxRetries() async throws {
        let limited = try TestSupport.fixture("rate_limit_error.json")
        StubURLProtocol.install { _ in (TestSupport.httpResponse(status: 429, headers: ["retry-after": "1"]), limited) }
        let recorder = SleepRecorder()

        await #expect(throws: ExtractionError.rateLimited(retryAfter: 1)) {
            try await makeExtractor(recorder: recorder).extract(from: .text("x"), context: TestSupport.context)
        }
        #expect(StubURLProtocol.requests.count == 3)
        #expect(recorder.recorded == [1, 1])
    }

    @Test func overloadedBacksOffExponentially() async throws {
        let overloaded = try TestSupport.fixture("overloaded_error.json")
        StubURLProtocol.install { _ in (TestSupport.httpResponse(status: 529), overloaded) }
        let recorder = SleepRecorder()

        await #expect(throws: ExtractionError.overloaded) {
            try await makeExtractor(recorder: recorder).extract(from: .text("x"), context: TestSupport.context)
        }
        #expect(recorder.recorded == [1, 2])
    }

    @Test func invalidKeyIsNotRetried() async throws {
        let auth = try TestSupport.fixture("authentication_error.json")
        StubURLProtocol.install { _ in (TestSupport.httpResponse(status: 401), auth) }
        let recorder = SleepRecorder()

        await #expect(throws: ExtractionError.invalidAPIKey) {
            try await makeExtractor(recorder: recorder).extract(from: .text("x"), context: TestSupport.context)
        }
        #expect(StubURLProtocol.requests.count == 1)
    }

    @Test func refusalSurfacesWithoutRetry() async throws {
        let refusal = try TestSupport.fixture("refusal.json")
        StubURLProtocol.install { _ in (TestSupport.httpResponse(status: 200), refusal) }

        await #expect(throws: ExtractionError.self) {
            try await makeExtractor(recorder: SleepRecorder()).extract(from: .text("x"), context: TestSupport.context)
        }
        #expect(StubURLProtocol.requests.count == 1)
    }

    @Test func malformedBodyIsReported() async throws {
        let malformed = try TestSupport.fixture("malformed.txt")
        StubURLProtocol.install { _ in (TestSupport.httpResponse(status: 200), malformed) }

        await #expect(throws: ExtractionError.malformedResponse("The response was not valid JSON.")) {
            try await makeExtractor(recorder: SleepRecorder()).extract(from: .text("x"), context: TestSupport.context)
        }
    }

    @Test func networkFailureIsRetriedThenReported() async throws {
        StubURLProtocol.install { _ in throw URLError(.notConnectedToInternet) }
        let recorder = SleepRecorder()

        await #expect(throws: ExtractionError.self) {
            try await makeExtractor(recorder: recorder).extract(from: .text("x"), context: TestSupport.context)
        }
        #expect(recorder.recorded == [1, 2])
    }
}

final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    func increment() -> Int { lock.withLock { value += 1; return value } }
}
