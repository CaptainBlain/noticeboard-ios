import Foundation
import UniformTypeIdentifiers

/// Something sent to Noticeboard through the share sheet, ready to read.
public enum SharedItem: Equatable, Sendable {
    /// A JPEG already prepared by `ImagePreparer`.
    case image(jpeg: Data)
    case text(String)
    case link(URL)
}

/// Turns the item providers the share sheet hands an extension into one `SharedItem`.
///
/// When several things arrive together, the most useful wins: an image (Photos, or an image shared
/// from Safari), then a web link (Safari shares a page as a URL plus its title), then plain text.
/// Plain text that is just a link is treated as a link.
public enum SharedItemReader {
    public enum Failure: Error, Equatable, Sendable {
        /// Nothing we can read was shared.
        case nothingToRead
        /// An item was shared but could not be loaded.
        case unreadable
    }

    /// Long text is cut down before it is sent; a poster never needs more than this.
    public static let maxTextLength = 20_000

    public enum Kind: Equatable, Sendable {
        case image
        case link
        case text
    }

    /// Which provider to read, and as what. Pure, so it can be tested without loading anything.
    public static func choose(from providers: [NSItemProvider]) -> (provider: NSItemProvider, kind: Kind)? {
        if let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.image.identifier) }) {
            return (provider, .image)
        }
        if let provider = providers.first(where: isWebLink) {
            return (provider, .link)
        }
        if let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) }) {
            return (provider, .text)
        }
        return nil
    }

    /// Loads and prepares the chosen item. Images are downscaled while they are still a file,
    /// so a full size photo never sits in the extension's memory.
    public static func read(from providers: [NSItemProvider]) async throws -> SharedItem {
        guard let (provider, kind) = choose(from: providers) else { throw Failure.nothingToRead }
        switch kind {
        case .image:
            return .image(jpeg: try await loadImage(from: provider))
        case .link:
            let url = try await loadURL(from: provider)
            return try item(fromLink: url)
        case .text:
            let text = try await loadText(from: provider)
            return try item(fromText: text)
        }
    }

    /// Classifies shared text: a lone link becomes `.link`, anything else is trimmed and capped.
    public static func item(fromText text: String) throws -> SharedItem {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw Failure.nothingToRead }
        if let url = LinkDetector.singleLink(in: trimmed) { return .link(url) }
        return .text(String(trimmed.prefix(maxTextLength)))
    }

    /// Only web links are fetched. Anything else that arrives as a URL is read as text.
    public static func item(fromLink url: URL) throws -> SharedItem {
        if let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" {
            return .link(url)
        }
        guard !url.isFileURL, !url.absoluteString.isEmpty else { throw Failure.nothingToRead }
        return .text(String(url.absoluteString.prefix(maxTextLength)))
    }

    // MARK: Loading

    private static func isWebLink(_ provider: NSItemProvider) -> Bool {
        provider.hasItemConformingToTypeIdentifier(UTType.url.identifier)
            && !provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier)
    }

    private static func loadImage(from provider: NSItemProvider) async throws -> Data {
        do {
            return try await withCheckedThrowingContinuation { continuation in
                // The file only exists until this handler returns, so it is prepared here.
                _ = provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { url, error in
                    guard let url else {
                        continuation.resume(throwing: error ?? Failure.unreadable)
                        return
                    }
                    continuation.resume(with: Result { try ImagePreparer.prepare(contentsOf: url) })
                }
            }
        } catch {
            // Some sources only offer the image in memory.
            return try await withCheckedThrowingContinuation { continuation in
                _ = provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, error in
                    guard let data else {
                        continuation.resume(throwing: error ?? Failure.unreadable)
                        return
                    }
                    continuation.resume(with: Result { try ImagePreparer.prepare(data) })
                }
            }
        }
    }

    /// `loadItem` is used rather than `loadObject`, because senders register links and text in
    /// several shapes (an object, a string or raw bytes) and `loadItem` accepts all of them.
    private static func loadURL(from provider: NSItemProvider) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.url.identifier, options: nil) { item, error in
                let url: URL? = switch item {
                case let url as URL: url
                case let data as Data: URL(dataRepresentation: data, relativeTo: nil)
                case let string as String: URL(string: string.trimmingCharacters(in: .whitespacesAndNewlines))
                default: nil
                }
                if let url {
                    continuation.resume(returning: url)
                } else {
                    continuation.resume(throwing: error ?? Failure.unreadable)
                }
            }
        }
    }

    private static func loadText(from provider: NSItemProvider) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { item, error in
                let text: String? = switch item {
                case let string as String: string
                case let attributed as NSAttributedString: attributed.string
                case let data as Data: String(data: data, encoding: .utf8)
                case let url as URL: url.absoluteString
                default: nil
                }
                if let text {
                    continuation.resume(returning: text)
                } else {
                    continuation.resume(throwing: error ?? Failure.unreadable)
                }
            }
        }
    }
}
