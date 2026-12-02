import NoticeboardKit
import SwiftData
import SwiftUI

@main
struct NoticeboardApp: App {
    @State private var settings = AppSettings(
        keyStore: LaunchOptions.isScreenshotMode ? InMemoryAPIKeyStore() : KeychainAPIKeyStore.resolveShared(),
        storeProblem: Self.board.problem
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
        .modelContainer(Self.board.container)
    }

    @ViewBuilder
    private var root: some View {
        #if DEBUG
        if LaunchOptions.showShareExtension {
            ShareExtensionPreviewHost()
        } else {
            BoardView(refreshToken: boardGeneration)
        }
        #else
        BoardView(refreshToken: boardGeneration)
        #endif
    }

    /// The board lives in the app group container so the share extension can add to it. The first
    /// launch after updating moves an existing board there (see `BoardStore`).
    ///
    /// Debug builds launched with `-UseSampleBoard` show the preview sample events in memory,
    /// which is how the README screenshots are captured. Release builds always use the real store.
    private static let board: (container: ModelContainer, problem: BoardStore.Problem?) = {
        #if DEBUG
        if LaunchOptions.useSampleBoard || LaunchOptions.showShareExtension {
            return (PreviewData.container, nil)
        }
        if LaunchOptions.useEmptyBoard {
            return (PreviewData.emptyContainer, nil)
        }
        #endif
        let opened = try! BoardStore.openBoard()
        return (opened.container, opened.problem)
    }()
}
