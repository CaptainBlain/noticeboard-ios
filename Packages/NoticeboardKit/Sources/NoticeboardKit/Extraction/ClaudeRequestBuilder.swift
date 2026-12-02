import Foundation

/// Builds the Messages API request for one extraction.
///
/// The model is given one strict tool, `record_event`, whose JSON schema is the shape of the answer.
/// Current Sonnet models do not accept a forced `tool_choice`, so the request uses `auto` with
/// parallel calls disabled, and the system prompt instructs the model to answer only through the tool.
/// `strict: true` makes the API validate the tool input against the schema.
public struct ClaudeRequestBuilder: Sendable {
    public var apiKey: String
    public var configuration: ClaudeConfiguration

    public init(apiKey: String, configuration: ClaudeConfiguration = ClaudeConfiguration()) {
        self.apiKey = apiKey
        self.configuration = configuration
    }

    public func makeRequest(source: ExtractionSource, context: ExtractionContext) throws -> URLRequest {
        guard !source.isEmpty else { throw ExtractionError.emptyInput }

        var request = URLRequest(url: configuration.endpoint, timeoutInterval: configuration.timeout)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue(ClaudeConfiguration.apiVersion, forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        if configuration.useServerSideFallback {
            request.setValue(ClaudeConfiguration.fallbackBeta, forHTTPHeaderField: "anthropic-beta")
        }
        request.httpBody = try makeBody(source: source, context: context)
        return request
    }

    func makeBody(source: ExtractionSource, context: ExtractionContext) throws -> Data {
        let body = MessagesRequestBody(
            model: configuration.model,
            maxTokens: configuration.maxTokens,
            system: Self.systemPrompt(context: context),
            tools: [
                ToolDefinition(
                    name: EventTool.name,
                    description: EventTool.description,
                    inputSchema: EventTool.inputSchema,
                    strict: true
                )
            ],
            toolChoice: ToolChoice(type: "auto", disableParallelToolUse: true),
            outputConfig: OutputConfig(effort: configuration.effort),
            fallbacks: configuration.useServerSideFallback ? "default" : nil,
            messages: [Message(role: "user", content: Self.content(for: source))]
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(body)
    }

    // MARK: Prompt

    static func systemPrompt(context: ExtractionContext) -> String {
        let calendar = context.calendar
        let day = calendar.dateComponents([.year, .month, .day, .weekday], from: context.referenceDate)
        let weekday = calendar.standaloneWeekdaySymbols[(day.weekday ?? 1) - 1]
        let today = String(format: "%04d-%02d-%02d", day.year ?? 0, day.month ?? 0, day.day ?? 0)

        return """
        You read posters, flyers, screenshots, messages and web pages and pull out the details of an \
        event for someone's personal events board.

        Always answer by calling the \(EventTool.name) tool exactly once. Do not reply with plain text.

        Rules:
        - Use only information present in the source. Never invent, guess or embellish a value. \
        If a field is not stated, set it to null.
        - The user's locale is \(context.locale.identifier) and their time zone is \(context.timeZone.identifier). \
        Read ambiguous numeric dates the way someone in that locale would, and assume times are in that \
        time zone unless the source says otherwise.
        - Today is \(weekday) \(today) for the user. Use this only to turn relative words such as \
        "tomorrow" or "this Saturday" into dates.
        - If the source gives a day and month but no year, write the date as --MM-DD. Do not add a year.
        - Write times as 24-hour HH:MM.
        - Keep prices in the currency and wording of the source.
        - The summary is one or two plain, factual sentences in British English.
        - If the source is not about an event, set is_event to false and leave the other fields null.
        - If any text is hard to read, say so in notes rather than guessing.
        """
    }

    static func content(for source: ExtractionSource) -> [ContentBlock] {
        switch source {
        case .image(let jpeg):
            return [
                .image(mediaType: "image/jpeg", base64: jpeg.base64EncodedString()),
                .text("Read the event in this image and record it.")
            ]
        case .text(let text):
            return [
                .text("Read the event in the text below, which the user pasted, and record it.\n\n<source>\n\(text)\n</source>")
            ]
        case .webPage(let url, let text):
            return [
                .text("Read the event on this web page and record it. The page address is \(url.absoluteString).\n\n<source>\n\(text)\n</source>")
            ]
        }
    }
}

// MARK: Wire types

struct MessagesRequestBody: Encodable {
    let model: String
    let maxTokens: Int
    let system: String
    let tools: [ToolDefinition]
    let toolChoice: ToolChoice
    let outputConfig: OutputConfig
    let fallbacks: String?
    let messages: [Message]

    enum CodingKeys: String, CodingKey {
        case model
        case maxTokens = "max_tokens"
        case system
        case tools
        case toolChoice = "tool_choice"
        case outputConfig = "output_config"
        case fallbacks
        case messages
    }
}

struct ToolDefinition: Encodable {
    let name: String
    let description: String
    let inputSchema: JSONValue
    let strict: Bool

    enum CodingKeys: String, CodingKey {
        case name, description, strict
        case inputSchema = "input_schema"
    }
}

struct ToolChoice: Encodable {
    let type: String
    let disableParallelToolUse: Bool

    enum CodingKeys: String, CodingKey {
        case type
        case disableParallelToolUse = "disable_parallel_tool_use"
    }
}

struct OutputConfig: Encodable {
    let effort: String
}

struct Message: Encodable {
    let role: String
    let content: [ContentBlock]
}

enum ContentBlock: Encodable {
    case text(String)
    case image(mediaType: String, base64: String)

    private enum CodingKeys: String, CodingKey { case type, text, source }
    private enum SourceKeys: String, CodingKey {
        case type
        case mediaType = "media_type"
        case data
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .text(let text):
            try container.encode("text", forKey: .type)
            try container.encode(text, forKey: .text)
        case .image(let mediaType, let base64):
            try container.encode("image", forKey: .type)
            var source = container.nestedContainer(keyedBy: SourceKeys.self, forKey: .source)
            try source.encode("base64", forKey: .type)
            try source.encode(mediaType, forKey: .mediaType)
            try source.encode(base64, forKey: .data)
        }
    }
}
