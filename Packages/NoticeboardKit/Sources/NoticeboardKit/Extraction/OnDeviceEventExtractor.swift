import Foundation
import ImageIO
import Vision

/// Reads an event without Claude: Vision recognises the text on a poster, then `PosterTextParser`
/// picks out the title, date, times, venue, address, price and booking link.
///
/// Every result carries `offlineNote`, so the review screen can label it as an offline result.
public struct OnDeviceEventExtractor: EventExtractor {
    public static let offlineNote = "Read on this device without Claude, so only the title, date, time, venue, price and link were picked out. Check each one."

    public init() {}

    public func extract(from source: ExtractionSource, context: ExtractionContext) async throws -> ExtractedEvent {
        guard !source.isEmpty else { throw ExtractionError.emptyInput }
        let lines: [RecognisedLine]
        var pageURL: URL?
        switch source {
        case .image(let jpeg):
            lines = try await Task.detached(priority: .userInitiated) {
                try TextRecogniser.lines(in: jpeg)
            }.value
        case .text(let text):
            lines = RecognisedLine.lines(in: text)
        case .webPage(let url, let text):
            lines = RecognisedLine.lines(in: text)
            pageURL = url
        }
        try Task.checkCancellation()

        var event = PosterTextParser(context: context).parse(lines)
        if event.bookingURL == nil { event.bookingURL = pageURL }
        // A line of text with no date, place or price is not an event.
        guard event.start != nil || !event.venue.isBlank || !event.address.isBlank || !event.price.isBlank else {
            throw ExtractionError.noEventFound
        }
        event.notes.append(Self.offlineNote)
        return event
    }
}

/// Recognises printed text in an image with Vision, top to bottom.
enum TextRecogniser {
    static func lines(in imageData: Data) throws -> [RecognisedLine] {
        guard let source = CGImageSourceCreateWithData(imageData as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { throw ExtractionError.badRequest(message: "That photo could not be opened.") }

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["en-GB"]
        request.usesLanguageCorrection = true
        do {
            try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        } catch {
            throw ExtractionError.noEventFound
        }

        let observations = (request.results ?? []).compactMap { observation -> (CGRect, String)? in
            guard let text = observation.topCandidates(1).first?.string else { return nil }
            return (observation.boundingBox, text)
        }
        // Vision's origin is bottom left, so higher lines have a larger y.
        return observations
            .sorted { lhs, rhs in
                lhs.0.midY != rhs.0.midY ? lhs.0.midY > rhs.0.midY : lhs.0.minX < rhs.0.minX
            }
            .map { RecognisedLine($0.1, prominence: Double($0.0.height)) }
    }
}
