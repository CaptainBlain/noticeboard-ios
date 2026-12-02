import Foundation

/// Fetches a web page directly from the device and reduces it to readable text for extraction.
public struct WebPageReader: Sendable {
    /// Upper bound on characters sent for extraction. Event pages put the details near the top.
    public static let characterLimit = 40_000

    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func read(_ url: URL) async throws -> String {
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.setValue("text/html,text/plain;q=0.9", forHTTPHeaderField: "Accept")
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw ExtractionError.network("That page could not be opened.")
        }
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw ExtractionError.network("That page could not be opened.")
        }
        let html = String(decoding: data, as: UTF8.self)
        let text = Self.readableText(fromHTML: html)
        guard !text.isEmpty else { throw ExtractionError.noEventFound }
        return text
    }

    /// Keeps the title and description metadata, drops scripts, styles and tags, and tidies whitespace.
    public static func readableText(fromHTML html: String) -> String {
        var lines: [String] = []
        if let title = firstMatch(#"<title[^>]*>(.*?)</title>"#, in: html) {
            lines.append("Title: \(decodeEntities(title))")
        }
        for property in ["og:title", "og:description", "description"] {
            let pattern = #"<meta[^>]+(?:property|name)=["']\#(property)["'][^>]*content=["']([^"']*)["']"#
            if let value = firstMatch(pattern, in: html) {
                lines.append("\(property): \(decodeEntities(value))")
            }
        }

        var body = html
        for pattern in [#"<script\b.*?</script>"#, #"<style\b.*?</style>"#, #"<noscript\b.*?</noscript>"#, #"<!--.*?-->"#] {
            body = body.replacingOccurrences(of: pattern, with: " ", options: [.regularExpression, .caseInsensitive])
        }
        body = body.replacingOccurrences(of: #"<(br|/p|/div|/li|/h[1-6]|/tr)[^>]*>"#, with: "\n", options: [.regularExpression, .caseInsensitive])
        body = body.replacingOccurrences(of: #"<[^>]+>"#, with: " ", options: .regularExpression)
        body = decodeEntities(body)

        let bodyLines = body
            .components(separatedBy: .newlines)
            .map { $0.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        lines.append(contentsOf: bodyLines)

        let text = lines.joined(separator: "\n")
        return String(text.prefix(characterLimit))
    }

    static func firstMatch(_ pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              match.numberOfRanges > 1,
              let range = Range(match.range(at: 1), in: text)
        else { return nil }
        let value = text[range].trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    static func decodeEntities(_ text: String) -> String {
        let entities = ["&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&#39;": "'", "&apos;": "'", "&nbsp;": " ", "&pound;": "\u{00A3}", "&euro;": "\u{20AC}"]
        var result = text
        for (entity, value) in entities {
            result = result.replacingOccurrences(of: entity, with: value)
        }
        return result
    }
}
