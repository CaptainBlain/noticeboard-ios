import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Downscales and compresses photos before they leave the device.
///
/// Images are resized so the long edge is at most 1568 pixels, the size Claude reads at without
/// resizing again, then encoded as JPEG, lowering quality until the result fits the byte budget.
public enum ImagePreparer {
    public static let maxPixelLength = 1568
    public static let maxBytes = 3_500_000

    public enum Failure: Error, Equatable {
        case unreadableImage
        case encodingFailed
    }

    public static func prepare(_ data: Data, maxPixelLength: Int = maxPixelLength, maxBytes: Int = maxBytes) throws -> Data {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            throw Failure.unreadableImage
        }
        return try prepare(source: source, maxPixelLength: maxPixelLength, maxBytes: maxBytes)
    }

    /// Reads straight from a file, so a large photo is never held in memory at full size.
    /// The share extension uses this, as extensions have a tight memory limit.
    public static func prepare(contentsOf url: URL, maxPixelLength: Int = maxPixelLength, maxBytes: Int = maxBytes) throws -> Data {
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions as CFDictionary) else {
            throw Failure.unreadableImage
        }
        return try prepare(source: source, maxPixelLength: maxPixelLength, maxBytes: maxBytes)
    }

    private static func prepare(source: CGImageSource, maxPixelLength: Int, maxBytes: Int) throws -> Data {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelLength
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw Failure.unreadableImage
        }

        for quality in [0.82, 0.7, 0.55, 0.4] {
            let encoded = try encodeJPEG(image, quality: quality)
            if encoded.count <= maxBytes { return encoded }
        }
        throw Failure.encodingFailed
    }

    static func encodeJPEG(_ image: CGImage, quality: Double) throws -> Data {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw Failure.encodingFailed
        }
        let properties: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: quality]
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw Failure.encodingFailed }
        return output as Data
    }
}
