import Foundation

/// Settings for talking to the Anthropic Messages API.
public struct ClaudeConfiguration: Sendable, Equatable {
    public static let defaultModel = "claude-sonnet-5-5"
    public static let apiVersion = "2023-06-01"
    /// Lets the API retry a refused request on a suitable fallback model server side.
    public static let fallbackBeta = "server-side-fallback-2026-07-01"

    public var endpoint: URL
    public var model: String
    public var maxTokens: Int
    /// Effort trades depth of reasoning for speed and cost. Reading a poster is a light task.
    public var effort: String
    public var useServerSideFallback: Bool
    /// How many times a rate limited or overloaded request is retried automatically.
    public var maxRetries: Int
    /// Longest `retry-after` the app is willing to wait for silently before reporting back.
    public var maxAutomaticRetryDelay: TimeInterval
    public var timeout: TimeInterval

    public init(
        endpoint: URL = URL(string: "https://api.anthropic.com/v1/messages")!,
        model: String = ClaudeConfiguration.defaultModel,
        maxTokens: Int = 4096,
        effort: String = "low",
        useServerSideFallback: Bool = true,
        maxRetries: Int = 2,
        maxAutomaticRetryDelay: TimeInterval = 20,
        timeout: TimeInterval = 90
    ) {
        self.endpoint = endpoint
        self.model = model
        self.maxTokens = maxTokens
        self.effort = effort
        self.useServerSideFallback = useServerSideFallback
        self.maxRetries = maxRetries
        self.maxAutomaticRetryDelay = maxAutomaticRetryDelay
        self.timeout = timeout
    }
}
