import SwiftData
import UIKit

extension ModelContext {
    /// Saves inside a short background task. The store lives in the shared app group container,
    /// and iOS terminates an app (0xdead10cc) that is suspended while SQLite holds a lock on a
    /// file there, so a save that coincides with going to the background is given time to finish.
    @MainActor
    func saveKeepingAppAwake() throws {
        let task = BackgroundTask()
        defer { task.end() }
        try save()
    }
}

@MainActor
private final class BackgroundTask {
    private var identifier = UIBackgroundTaskIdentifier.invalid

    init() {
        identifier = UIApplication.shared.beginBackgroundTask(withName: "Save board") { [weak self] in
            self?.end()
        }
    }

    func end() {
        guard identifier != .invalid else { return }
        UIApplication.shared.endBackgroundTask(identifier)
        identifier = .invalid
    }
}
