import Foundation
import Testing
@testable import NoticeboardKit

@Suite("Claude request building")
struct RequestBuilderTests {
    let builder = ClaudeRequestBuilder(apiKey: "sk-ant-test-key")

    private func body(for source: ExtractionSource) throws -> JSONValue {
        let request = try builder.makeRequest(source: source, context: TestSupport.context)
        return try JSONDecoder().decode(JSONValue.self, from: try #require(request.httpBody))
    }

    @Test func setsMethodEndpointAndHeaders() throws {
        let request = try builder.makeRequest(source: .text("Quiz night Friday 8pm"), context: TestSupport.context)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.absoluteString == "https://api.anthropic.com/v1/messages")
        #expect(request.value(forHTTPHeaderField: "x-api-key") == "sk-ant-test-key")
        #expect(request.value(forHTTPHeaderField: "anthropic-version") == "2023-06-01")
        #expect(request.value(forHTTPHeaderField: "content-type") == "application/json")
        #expect(request.value(forHTTPHeaderField: "anthropic-beta") == "server-side-fallback-2026-07-01")
    }

    @Test func omitsFallbackWhenDisabled() throws {
        let builder = ClaudeRequestBuilder(apiKey: "k", configuration: ClaudeConfiguration(useServerSideFallback: false))
        let request = try builder.makeRequest(source: .text("x"), context: TestSupport.context)
        #expect(request.value(forHTTPHeaderField: "anthropic-beta") == nil)
        let body = try JSONDecoder().decode(JSONValue.self, from: try #require(request.httpBody))
        #expect(body["fallbacks"] == nil)
    }

    @Test func bodyDeclaresModelAndStrictEventTool() throws {
        let body = try body(for: .text("Quiz night Friday 8pm"))
        #expect(body["model"] == "claude-sonnet-5-5")
        #expect(body["max_tokens"] == .number(4096))
        #expect(body["fallbacks"] == "default")
        #expect(body["output_config"]?["effort"] == "low")

        guard case .array(let tools) = try #require(body["tools"]) else {
            Issue.record("tools is not an array"); return
        }
        #expect(tools.count == 1)
        let tool = try #require(tools.first)
        #expect(tool["name"] == "record_event")
        #expect(tool["strict"] == true)
        let schema = try #require(tool["input_schema"])
        #expect(schema["type"] == "object")
        #expect(schema["additionalProperties"] == false)
        #expect(schema["required"] == .array(EventTool.fieldNames.map { .string($0) }))
        #expect(schema["properties"]?["start_date"]?["type"] == ["string", "null"])
        #expect(schema["properties"]?["category"]?["enum"] == .array(EventCategory.allCases.map { .string($0.rawValue) }))
    }

    @Test func toolChoiceNamesNoForcedToolButDisablesParallelCalls() throws {
        // Sonnet 5.5 rejects forced tool_choice, so the request uses auto with a single call.
        let body = try body(for: .text("x"))
        #expect(body["tool_choice"] == ["type": "auto", "disable_parallel_tool_use": true])
        let system = try #require(body["system"]?.stringValue)
        #expect(system.contains("calling the record_event tool exactly once"))
    }

    @Test func systemPromptCarriesLocaleTimeZoneAndToday() throws {
        let system = try #require(try body(for: .text("x"))["system"]?.stringValue)
        #expect(system.contains("en_GB"))
        #expect(system.contains("Europe/London"))
        #expect(system.contains("Wednesday 2026-12-02"))
        #expect(system.contains("Never invent"))
        #expect(system.contains("--MM-DD"))
    }

    @Test func imageInputSendsBase64JPEGBeforeInstruction() throws {
        let jpeg = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x01, 0x02])
        let body = try body(for: .image(jpeg: jpeg))
        guard case .array(let messages) = try #require(body["messages"]),
              case .array(let content) = try #require(messages.first?["content"]) else {
            Issue.record("unexpected messages shape"); return
        }
        #expect(messages.first?["role"] == "user")
        #expect(content.count == 2)
        #expect(content[0]["type"] == "image")
        #expect(content[0]["source"]?["type"] == "base64")
        #expect(content[0]["source"]?["media_type"] == "image/jpeg")
        #expect(content[0]["source"]?["data"] == .string(jpeg.base64EncodedString()))
        #expect(content[1]["type"] == "text")
    }

    @Test func textAndWebInputsSendOnlyText() throws {
        let text = try body(for: .text("Jumble sale Saturday"))
        let web = try body(for: .webPage(url: URL(string: "https://example.com/e")!, text: "Open day"))
        for body in [text, web] {
            guard case .array(let messages) = try #require(body["messages"]),
                  case .array(let content) = try #require(messages.first?["content"]) else {
                Issue.record("unexpected messages shape"); return
            }
            #expect(content.count == 1)
            #expect(content[0]["type"] == "text")
        }
        let webText = try #require(web["messages"].flatMap { if case .array(let m) = $0 { m.first } else { nil } }?["content"])
        if case .array(let blocks) = webText {
            #expect(blocks[0]["text"]?.stringValue?.contains("https://example.com/e") == true)
        }
    }

    @Test func emptyInputIsRejectedBeforeAnyRequest() {
        #expect(throws: ExtractionError.emptyInput) {
            try builder.makeRequest(source: .text("   \n"), context: TestSupport.context)
        }
        #expect(throws: ExtractionError.emptyInput) {
            try builder.makeRequest(source: .image(jpeg: Data()), context: TestSupport.context)
        }
    }
}
