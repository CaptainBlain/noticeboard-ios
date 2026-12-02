import Foundation

/// Reads events with the Anthropic Messages API, using the user's own API key.
public struct ClaudeEventExtractor: EventExtractor {
    public typealias Sleeper = @Sendable (TimeInterval) async throws -> Void

    private let builder: ClaudeRequestBuilder
    private let session: URLSession
    private let sleep: Sleeper

    public init(
        apiKey: String,
        configuration: ClaudeConfiguration = ClaudeConfiguration(),
        session: URLSession = .shared,
        sleep: @escaping Sleeper = { seconds in try await Task.sleep(for: .seconds(seconds)) }
    ) {
        self.builder = ClaudeRequestBuilder(apiKey: apiKey, configuration: configuration)
        self.session = session
        self.sleep = sleep
    }

    public func extract(from source: ExtractionSource, context: ExtractionContext) async throws -> ExtractedEvent {
        let request = try builder.makeRequest(source: source, context: context)
        let parser = ClaudeResponseParser(context: context)
        var attempt = 0

        while true {
            do {
                return try await send(request, parser: parser)
            } catch let error as ExtractionError {
                guard attempt < builder.configuration.maxRetries,
                      let delay = retryDelay(for: error, attempt: attempt)
                else { throw error }
                attempt += 1
                try await sleep(delay)
            }
        }
    }

    private func send(_ request: URLRequest, parser: ClaudeResponseParser) async throws -> ExtractedEvent {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch let error as URLError {
            throw ExtractionError.network(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw ExtractionError.network("The server sent an unexpected response.")
        }
        guard (200..<300).contains(http.statusCode) else {
            throw ClaudeResponseParser.error(for: http, data: data)
        }
        return try parser.parse(data)
    }

    /// Returns how long to wait before retrying, or `nil` when the error should go straight to the user.
    func retryDelay(for error: ExtractionError, attempt: Int) -> TimeInterval? {
        let backoff = pow(2, Double(attempt))
        switch error {
        case .rateLimited(let retryAfter):
            let delay = retryAfter ?? backoff
            return delay <= builder.configuration.maxAutomaticRetryDelay ? delay : nil
        case .overloaded, .network:
            return backoff
        case .server(let status, _) where status >= 500:
            return backoff
        default:
            return nil
        }
    }
}
