import Foundation

/// Everything that can go wrong while reading an event, phrased for the person using the app.
public enum ExtractionError: Error, Equatable, Sendable {
    case emptyInput
    case invalidAPIKey
    case rateLimited(retryAfter: TimeInterval?)
    case overloaded
    case server(status: Int, message: String?)
    case badRequest(message: String?)
    case refused(category: String?, explanation: String?)
    case noEventFound
    case truncated
    case malformedResponse(String)
    case network(String)
}

extension ExtractionError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .emptyInput:
            "There is nothing to read yet."
        case .invalidAPIKey:
            "Your Claude API key was not accepted."
        case .rateLimited(let retryAfter):
            if let retryAfter {
                "Claude is busy with your other requests. Try again in \(Int(retryAfter.rounded(.up))) seconds."
            } else {
                "Claude is busy with your other requests. Try again shortly."
            }
        case .overloaded:
            "Claude is very busy right now."
        case .server(let status, _):
            "The Claude API had a problem (status \(status))."
        case .badRequest(let message):
            message ?? "The request could not be processed."
        case .refused:
            "Claude declined to read this one."
        case .noEventFound:
            "We could not find an event in that."
        case .truncated:
            "The reply was cut short before the details were complete."
        case .malformedResponse:
            "The reply did not contain readable event details."
        case .network(let message):
            message
        }
    }

    public var recoverySuggestion: String? {
        switch self {
        case .emptyInput:
            "Choose a photo or paste some text first."
        case .invalidAPIKey:
            "Check the key in Settings. You can remove it to go back to demo mode."
        case .rateLimited, .overloaded, .server, .truncated, .malformedResponse:
            "Wait a moment and try again."
        case .badRequest:
            "Try a clearer photo or a shorter piece of text."
        case .refused:
            "Try a different photo or paste the details as text."
        case .noEventFound:
            "Try a photo where the poster fills the frame, or paste the details as text."
        case .network:
            "Check your connection and try again."
        }
    }
}
