import Foundation

/// Tries `primary` first and reads with `fallback` when the primary cannot be reached, for example
/// Claude with no connection falling back to `OnDeviceEventExtractor`.
///
/// Only connection problems fall back. Other errors, such as a rejected key or a refusal, are
/// passed on so the person can act on them.
public struct FallbackEventExtractor: EventExtractor {
    public let primary: any EventExtractor
    public let fallback: any EventExtractor

    public init(primary: any EventExtractor, fallback: any EventExtractor) {
        self.primary = primary
        self.fallback = fallback
    }

    public func extract(from source: ExtractionSource, context: ExtractionContext) async throws -> ExtractedEvent {
        do {
            return try await primary.extract(from: source, context: context)
        } catch ExtractionError.network {
            try Task.checkCancellation()
            return try await fallback.extract(from: source, context: context)
        }
    }
}
