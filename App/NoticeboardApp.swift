import NoticeboardKit
import SwiftData
import SwiftUI

@main
struct NoticeboardApp: App {
    @State private var settings = AppSettings(
        keyStore: LaunchOptions.isScreenshotMode ? InMemoryAPIKeyStore() : KeychainAPIKeyStore()
    )

    init() {
        NavigationBarStyle.apply()
    }

    var body: some Scene {
        WindowGroup {
            BoardView()
                .environment(settings)
                .preferredColorScheme(LaunchOptions.darkAppearance ? .dark : nil)
        }
        .modelContainer(Self.container)
    }

    /// Debug builds launched with `-UseSampleBoard` show the preview sample events in memory,
    /// which is how the README screenshots are captured. Release builds always use the real store.
    private static let container: ModelContainer = {
        #if DEBUG
        if LaunchOptions.useSampleBoard {
            return PreviewData.container
        }
        if LaunchOptions.useEmptyBoard {
            return PreviewData.emptyContainer
        }
        #endif
        return try! ModelContainer(for: SavedEvent.self)
    }()
}
