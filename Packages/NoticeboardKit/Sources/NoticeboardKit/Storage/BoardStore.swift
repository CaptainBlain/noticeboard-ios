import Foundation
import SwiftData

/// Where the board lives on disk, shared between the app and the share extension.
///
/// The store sits in the app group container so the share extension can save straight onto the
/// board. Before the extension existed the store lived in the app's own Application Support folder,
/// so the first launch after updating moves it across once (see `migrateLegacyStoreIfNeeded`).
public enum BoardStore {
    /// The app group both targets belong to. It also serves as the shared Keychain access group.
    public static let appGroupIdentifier = "group.com.brasslanternstudios.noticeboard"

    /// SwiftData's own default file name, kept so the external storage folder keeps its name too.
    public static let storeFileName = "default.store"

    /// The store in the app group container, or `nil` when the group is not available
    /// (for example an unsigned build), in which case callers fall back to the legacy location.
    public static func sharedStoreURL(
        groupIdentifier: String = appGroupIdentifier,
        fileManager: FileManager = .default
    ) -> URL? {
        guard let container = fileManager.containerURL(forSecurityApplicationGroupIdentifier: groupIdentifier) else {
            return nil
        }
        return storeURL(in: container.appending(path: "Library/Application Support", directoryHint: .isDirectory))
    }

    /// The shared store, only once the app has finished moving the board into it. The share
    /// extension saves only to a ready store: creating one before the app has moved the old board
    /// across would leave that board behind.
    public static func readySharedStoreURL(fileManager: FileManager = .default) -> URL? {
        guard let url = sharedStoreURL(fileManager: fileManager), isMigrated(url, fileManager: fileManager) else {
            return nil
        }
        return url
    }

    /// Where SwiftData kept the store before the app group: the app's Application Support folder.
    public static var legacyStoreURL: URL {
        storeURL(in: URL.applicationSupportDirectory)
    }

    static func storeURL(in directory: URL) -> URL {
        directory.appending(path: storeFileName, directoryHint: .notDirectory)
    }

    /// Every file that makes up a store: the SQLite file, its write ahead log and shared memory
    /// files, and the hidden folder SwiftData uses for `.externalStorage` attributes (poster images).
    public static func storeFiles(for storeURL: URL) -> [URL] {
        let directory = storeURL.deletingLastPathComponent()
        let name = storeURL.lastPathComponent
        let stem = storeURL.deletingPathExtension().lastPathComponent
        return [
            storeURL,
            directory.appending(path: "\(name)-wal", directoryHint: .notDirectory),
            directory.appending(path: "\(name)-shm", directoryHint: .notDirectory),
            directory.appending(path: ".\(stem)_SUPPORT", directoryHint: .isDirectory)
        ]
    }

    /// Written next to the shared store once every file is in place. Only this marker means
    /// "migrated": a store file on its own may be a copy that was interrupted.
    public static func migrationMarkerURL(for sharedURL: URL) -> URL {
        sharedURL.deletingLastPathComponent().appending(path: "\(sharedURL.lastPathComponent).migrated", directoryHint: .notDirectory)
    }

    public static func isMigrated(_ sharedURL: URL, fileManager: FileManager = .default) -> Bool {
        fileManager.fileExists(atPath: migrationMarkerURL(for: sharedURL).path(percentEncoded: false))
    }

    public enum MigrationResult: Equatable, Sendable {
        /// The legacy store was copied into the shared location. The legacy files stay until the
        /// shared store has been opened (see `removeLegacyStore`).
        case moved
        /// The marker is there, so nothing was touched.
        case alreadyShared
        /// There was no legacy store to move (a new install).
        case nothingToMove
    }

    /// Something the user should know about the board's storage.
    public enum Problem: Equatable, Sendable {
        /// The board could not be moved into the shared container this launch, so the app is
        /// using it where it was and the share extension cannot save yet. The next launch retries.
        case couldNotMove
    }

    /// Copies a store from `legacyURL` to `sharedURL`.
    ///
    /// Every file is first copied into a staging folder beside the shared store, then moved into
    /// place with renames, the SQLite file last, and finally the marker is written. If anything
    /// fails, or the app is killed part way, there is no marker, the legacy store is untouched, and
    /// the next launch starts again from it. Must run before any `ModelContainer` opens either store.
    @discardableResult
    public static func migrateLegacyStoreIfNeeded(
        from legacyURL: URL,
        to sharedURL: URL,
        fileManager: FileManager = .default
    ) throws -> MigrationResult {
        if isMigrated(sharedURL, fileManager: fileManager) { return .alreadyShared }
        let directory = sharedURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)

        guard exists(legacyURL, fileManager) else {
            try writeMarker(for: sharedURL)
            return .nothingToMove
        }

        let staging = directory.appending(path: ".\(sharedURL.lastPathComponent)-staging", directoryHint: .isDirectory)
        try? fileManager.removeItem(at: staging)
        try fileManager.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: staging) }

        // 1. Copy into staging. A failure here leaves the shared location as it was.
        var staged: [(staged: URL, destination: URL)] = []
        for (source, destination) in zip(storeFiles(for: legacyURL), storeFiles(for: sharedURL)) where exists(source, fileManager) {
            let copy = staging.appending(path: destination.lastPathComponent, directoryHint: destination.hasDirectoryPath ? .isDirectory : .notDirectory)
            try fileManager.copyItem(at: source, to: copy)
            staged.append((copy, destination))
        }

        // 2. Clear anything left by an earlier, interrupted attempt that this copy does not replace,
        // so a stale write ahead log can never be paired with a different database.
        let destinations = Set(staged.map(\.destination.lastPathComponent))
        for file in storeFiles(for: sharedURL) where !destinations.contains(file.lastPathComponent) && exists(file, fileManager) {
            try fileManager.removeItem(at: file)
        }

        // 3. Rename into place, the SQLite file last.
        for (copy, destination) in staged.reversed() {
            if exists(destination, fileManager) {
                _ = try fileManager.replaceItemAt(destination, withItemAt: copy)
            } else {
                try fileManager.moveItem(at: copy, to: destination)
            }
        }

        // 4. Only now is the move complete.
        try writeMarker(for: sharedURL)
        return .moved
    }

    /// Deletes the legacy store, once the move is complete. Call it only after a `ModelContainer`
    /// has opened the shared store successfully.
    public static func removeLegacyStore(at legacyURL: URL, sharedURL: URL, fileManager: FileManager = .default) {
        guard isMigrated(sharedURL, fileManager: fileManager) else { return }
        for file in storeFiles(for: legacyURL) where exists(file, fileManager) {
            try? fileManager.removeItem(at: file)
        }
    }

    /// The board's container, and anything worth telling the user about it.
    public struct OpenedBoard {
        public let container: ModelContainer
        public let url: URL
        public let problem: Problem?
    }

    /// Opens the board: moves it into the shared container if needed, opens it there, and only
    /// then removes the old copy. If the move fails, or the moved copy will not open, it opens the
    /// legacy store instead and reports `.couldNotMove`; the next launch tries again.
    public static func openBoard(
        legacyURL: URL = legacyStoreURL,
        sharedURL: URL? = sharedStoreURL(),
        fileManager: FileManager = .default
    ) throws -> OpenedBoard {
        guard let sharedURL else {
            // No app group (an unsigned build): keep the board where it has always been.
            return OpenedBoard(container: try makeContainer(at: legacyURL), url: legacyURL, problem: nil)
        }
        do {
            try migrateLegacyStoreIfNeeded(from: legacyURL, to: sharedURL, fileManager: fileManager)
        } catch {
            return OpenedBoard(container: try makeContainer(at: legacyURL), url: legacyURL, problem: .couldNotMove)
        }
        let container: ModelContainer
        do {
            container = try makeContainer(at: sharedURL)
        } catch {
            guard exists(legacyURL, fileManager) else { throw error }
            // The copy would not open. Forget it, so the next launch copies again.
            try? fileManager.removeItem(at: migrationMarkerURL(for: sharedURL))
            return OpenedBoard(container: try makeContainer(at: legacyURL), url: legacyURL, problem: .couldNotMove)
        }
        removeLegacyStore(at: legacyURL, sharedURL: sharedURL, fileManager: fileManager)
        return OpenedBoard(container: container, url: sharedURL, problem: nil)
    }

    /// Opens the board's container at `url`.
    public static func makeContainer(at url: URL) throws -> ModelContainer {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let configuration = ModelConfiguration(url: url)
        return try ModelContainer(for: SavedEvent.self, configurations: configuration)
    }

    private static func exists(_ url: URL, _ fileManager: FileManager) -> Bool {
        fileManager.fileExists(atPath: url.path(percentEncoded: false))
    }

    private static func writeMarker(for sharedURL: URL) throws {
        try Data("1".utf8).write(to: migrationMarkerURL(for: sharedURL), options: .atomic)
    }
}

/// A small flag in the shared defaults that tells the app the extension added something,
/// so the board can refetch when the app comes back to the foreground.
public struct BoardChangeSignal: @unchecked Sendable {
    static let key = "boardChangedAt"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults? = UserDefaults(suiteName: BoardStore.appGroupIdentifier)) {
        self.defaults = defaults ?? .standard
    }

    /// Called by the extension after it saves.
    public func markChanged(at date: Date = .now) {
        defaults.set(date.timeIntervalSinceReferenceDate, forKey: Self.key)
    }

    /// When the extension last saved, if ever.
    public var lastChange: Date? {
        let value = defaults.double(forKey: Self.key)
        return value > 0 ? Date(timeIntervalSinceReferenceDate: value) : nil
    }
}
