import NoticeboardKit
import SwiftData
import SwiftUI

@main
struct NoticeboardApp: App {
    @State private var settings = AppSettings(
        keyStore: LaunchOptions.isScreenshotMode ? InMemoryAPIKeyStore() : KeychainAPIKeyStore.resolveShared()
    )
    @Environment(\.scenePhase) private var scenePhase
    /// Changes when the share extension has saved an event, so the board fetches again.
    @State private var boardGeneration = BoardChangeSignal().lastChange

    init() {
        NavigationBarStyle.apply()
    }

    var body: some Scene {
        WindowGroup {
            root
                .environment(settings)
                .preferredColorScheme(LaunchOptions.darkAppearance ? .dark : nil)
                .onChange(of: scenePhase) { _, phase in
                    guard phase == .active else { return }
                    let latest = BoardChangeSignal().lastChange
                    if latest != boardGeneration { boardGeneration = latest }
                }
        }
        .modelContainer(Self.container)
    }

    @ViewBuilder
    private var root: some View {
        #if DEBUG
        if LaunchOptions.showShareExtension {
            ShareExtensionPreviewHost()
        } else {
            BoardView().id(boardGeneration)
        }
        #else
        BoardView().id(boardGeneration)
        #endif
    }

    /// The board lives in the app group container so the share extension can add to it. The first
    /// launch after updating moves an existing board there (see `BoardStore`).
    ///
    /// Debug builds launched with `-UseSampleBoard` show the preview sample events in memory,
    /// which is how the README screenshots are captured. Release builds always use the real store.
    private static let container: ModelContainer = {
        #if DEBUG
        if LaunchOptions.useSampleBoard || LaunchOptions.showShareExtension {
            return PreviewData.container
        }
        if LaunchOptions.useEmptyBoard {
            return PreviewData.emptyContainer
        }
        #endif
        return try! BoardStore.makeContainer(at: BoardStore.resolveStoreURL())
    }()
}
