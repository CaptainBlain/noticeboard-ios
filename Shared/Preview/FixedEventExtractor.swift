import NoticeboardKit

#if DEBUG
/// Always returns the same event. Used by screenshot runs so the review matches the sample poster.
struct FixedEventExtractor: EventExtractor {
    let event: ExtractedEvent
    let delay: Duration

    func extract(from source: ExtractionSource, context: ExtractionContext) async throws -> ExtractedEvent {
        try await Task.sleep(for: delay)
        return event
    }
}
#endif
