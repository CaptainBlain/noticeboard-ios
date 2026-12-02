import Foundation

/// Turns a photo, pasted text or web page into structured event details.
public protocol EventExtractor: Sendable {
    func extract(from source: ExtractionSource, context: ExtractionContext) async throws -> ExtractedEvent
}
