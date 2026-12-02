import NoticeboardKit
import SwiftData
import SwiftUI

@main
struct NoticeboardApp: App {
    @State private var settings = AppSettings(keyStore: KeychainAPIKeyStore())

    init() {
        NavigationBarStyle.apply()
    }

    var body: some Scene {
        WindowGroup {
            BoardView()
                .environment(settings)
        }
        .modelContainer(for: SavedEvent.self)
    }
}
