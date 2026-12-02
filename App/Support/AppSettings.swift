import NoticeboardKit
import Observation
import SwiftUI

/// App wide settings. The API key itself never leaves the key store; the UI only sees a masked hint.
@MainActor
@Observable
final class AppSettings {
    private let keyStore: any APIKeyStoring
    private(set) var maskedKey: String?
    var configuration = ClaudeConfiguration()

    init(keyStore: any APIKeyStoring) {
        self.keyStore = keyStore
        refresh()
    }

    /// Demo mode stays on until a key has been saved.
    var isDemoMode: Bool { maskedKey == nil }

    /// Whether to show demo mode notices around the app. Screenshot runs hide them.
    var showsDemoNotices: Bool { isDemoMode && !LaunchOptions.isScreenshotMode }

    func saveKey(_ key: String) throws {
        try keyStore.saveKey(key)
        refresh()
    }

    func removeKey() throws {
        try keyStore.deleteKey()
        refresh()
    }

    func makeExtractor() -> any EventExtractor {
        #if DEBUG
        if LaunchOptions.autoCaptureSamplePoster {
            return FixedEventExtractor(event: PreviewData.extracted, delay: LaunchOptions.freezeExtraction ? .seconds(3600) : .seconds(2))
        }
        #endif
        if let key = try? keyStore.readKey(), !key.isEmpty {
            return ClaudeEventExtractor(apiKey: key, configuration: configuration)
        }
        return DemoEventExtractor()
    }

    private func refresh() {
        guard let key = try? keyStore.readKey(), !key.isEmpty else {
            maskedKey = nil
            return
        }
        maskedKey = Self.mask(key)
    }

    /// Shows only the last four characters.
    static func mask(_ key: String) -> String {
        let suffix = key.suffix(4)
        return "\u{2022}\u{2022}\u{2022}\u{2022} \(suffix)"
    }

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

    static let preview = AppSettings(keyStore: InMemoryAPIKeyStore())
    static let previewWithKey = AppSettings(keyStore: InMemoryAPIKeyStore(key: "sk-ant-preview-1234"))
}
