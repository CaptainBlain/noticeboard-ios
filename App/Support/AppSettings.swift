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
    /// Set when the board could not be moved where the share extension can reach it this launch.
    let storeProblem: BoardStore.Problem?

    init(keyStore: any APIKeyStoring, storeProblem: BoardStore.Problem? = nil) {
        self.keyStore = keyStore
        self.storeProblem = storeProblem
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
        if LaunchOptions.chooseSamplePoster {
            // About as long as a real read, so every status line is seen.
            return FixedEventExtractor(event: PreviewData.extracted, delay: .seconds(6))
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

    static let preview = AppSettings(keyStore: InMemoryAPIKeyStore())
    static let previewWithKey = AppSettings(keyStore: InMemoryAPIKeyStore(key: "sk-ant-preview-1234"))
}
