import Foundation

/// Small helpers for links in pasted text and extracted booking URLs.
public enum LinkDetector {
    /// Returns a URL when the whole of `text` is a single web link.
    public static func singleLink(in text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(where: \.isWhitespace) else { return nil }
        return webURL(from: trimmed)
    }

    /// Accepts `https://`, `http://` and bare `www.` style links and returns an http(s) URL.
    public static func webURL(from string: String) -> URL? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        let candidate = trimmed.lowercased().hasPrefix("http") ? trimmed : "https://\(trimmed)"
        guard let url = URL(string: candidate),
              let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = url.host(), host.contains(".")
        else { return nil }
        return url
    }
}
