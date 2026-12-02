import Foundation

/// Turns a Messages API reply into an `ExtractedEvent`, or a precise `ExtractionError`.
public struct ClaudeResponseParser: Sendable {
    public var context: ExtractionContext

    public init(context: ExtractionContext) {
        self.context = context
    }

    /// Parses a successful (2xx) response body.
    public func parse(_ data: Data) throws -> ExtractedEvent {
        let response: MessagesResponse
        do {
            response = try JSONDecoder().decode(MessagesResponse.self, from: data)
        } catch {
            throw ExtractionError.malformedResponse("The response was not valid JSON.")
        }

        if response.stopReason == "refusal" {
            throw ExtractionError.refused(
                category: response.stopDetails?.category,
                explanation: response.stopDetails?.explanation
            )
        }

        guard let payload = response.content.lazy.compactMap(\.eventPayload).first else {
            if response.stopReason == "max_tokens" { throw ExtractionError.truncated }
            throw ExtractionError.malformedResponse("The model did not call \(EventTool.name).")
        }

        let event = map(payload)
        if payload.isEvent == false || event.isEmpty {
            throw ExtractionError.noEventFound
        }
        return event
    }

    /// Maps an error (non 2xx) response to an `ExtractionError`.
    public static func error(for response: HTTPURLResponse, data: Data) -> ExtractionError {
        let message = (try? JSONDecoder().decode(APIErrorEnvelope.self, from: data))?.error.message
        switch response.statusCode {
        case 401, 403:
            return .invalidAPIKey
        case 429:
            return .rateLimited(retryAfter: retryAfter(from: response))
        case 529, 503:
            return .overloaded
        case 400, 404, 413, 422:
            return .badRequest(message: message)
        default:
            return .server(status: response.statusCode, message: message)
        }
    }

    static func retryAfter(from response: HTTPURLResponse) -> TimeInterval? {
        guard let value = response.value(forHTTPHeaderField: "retry-after")?
            .trimmingCharacters(in: .whitespaces) else { return nil }
        if let seconds = TimeInterval(value), seconds >= 0 { return seconds }
        // retry-after may also be an HTTP date.
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "GMT")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        if let date = formatter.date(from: value) {
            return max(0, date.timeIntervalSinceNow)
        }
        return nil
    }

    func map(_ payload: EventPayload) -> ExtractedEvent {
        let normaliser = DateNormaliser(calendar: context.calendar, referenceDate: context.referenceDate)
        let dates = normaliser.normalise(
            startDate: payload.startDate,
            startTime: payload.startTime,
            endDate: payload.endDate,
            endTime: payload.endTime
        )
        var notes = payload.notes ?? []
        if payload.startDate != nil, dates.start == nil {
            notes.append("The date on the source could not be read reliably.")
        }

        return ExtractedEvent(
            title: payload.title.cleaned,
            start: dates.start,
            end: dates.end,
            isAllDay: dates.isAllDay,
            venue: payload.venue.cleaned,
            address: payload.address.cleaned,
            price: payload.price.cleaned,
            organiser: payload.organiser.cleaned,
            bookingURL: payload.bookingURL.cleaned.flatMap(LinkDetector.webURL(from:)),
            summary: payload.summary.cleaned,
            category: payload.category.flatMap(EventCategory.init(rawValue:)) ?? .other,
            notes: notes.compactMap { Optional($0).cleaned },
            yearWasInferred: dates.yearWasInferred
        )
    }
}

// MARK: Wire types

struct MessagesResponse: Decodable {
    let content: [ResponseBlock]
    let stopReason: String?
    let stopDetails: StopDetails?

    enum CodingKeys: String, CodingKey {
        case content
        case stopReason = "stop_reason"
        case stopDetails = "stop_details"
    }
}

struct StopDetails: Decodable {
    let category: String?
    let explanation: String?
}

/// Only `tool_use` blocks for our tool matter. Text and thinking blocks are skipped.
struct ResponseBlock: Decodable {
    let eventPayload: EventPayload?

    private enum CodingKeys: String, CodingKey { case type, name, input }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .type)
        let name = try container.decodeIfPresent(String.self, forKey: .name)
        if type == "tool_use", name == EventTool.name {
            eventPayload = try container.decode(EventPayload.self, forKey: .input)
        } else {
            eventPayload = nil
        }
    }
}

/// The tool input. Every key is decoded leniently so a missing field becomes `nil` rather than a failure.
struct EventPayload: Decodable {
    let isEvent: Bool?
    let title: String?
    let startDate: String?
    let startTime: String?
    let endDate: String?
    let endTime: String?
    let venue: String?
    let address: String?
    let price: String?
    let organiser: String?
    let bookingURL: String?
    let summary: String?
    let category: String?
    let notes: [String]?

    enum CodingKeys: String, CodingKey {
        case isEvent = "is_event"
        case title
        case startDate = "start_date"
        case startTime = "start_time"
        case endDate = "end_date"
        case endTime = "end_time"
        case venue, address, price, organiser
        case bookingURL = "booking_url"
        case summary, category, notes
    }
}

struct APIErrorEnvelope: Decodable {
    struct Detail: Decodable {
        let type: String?
        let message: String?
    }
    let error: Detail
}

extension Optional where Wrapped == String {
    /// Trims whitespace and treats empty strings, and the literal word "null", as missing.
    var cleaned: String? {
        guard let trimmed = self?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty,
              trimmed.lowercased() != "null"
        else { return nil }
        return trimmed
    }
}
