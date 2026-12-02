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

    /// The shared store, only if the app has already created it. The share extension saves only
    /// to an existing store: creating one before the app has moved the old board across would
    /// leave that board behind.
    public static func existingSharedStoreURL(fileManager: FileManager = .default) -> URL? {
        guard let url = sharedStoreURL(fileManager: fileManager),
              fileManager.fileExists(atPath: url.path(percentEncoded: false))
        else { return nil }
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

    public enum MigrationResult: Equatable, Sendable {
        /// The legacy store was copied into the shared location and removed from the old one.
        case moved
        /// The shared store already exists, so nothing was touched.
        case alreadyShared
        /// There was no legacy store to move (a new install).
        case nothingToMove
    }

    /// Moves a store from `legacyURL` to `sharedURL` once.
    ///
    /// Files are copied first and the legacy files are only removed after every copy has
    /// succeeded. If a copy fails, the partial copies are removed and the error is thrown, so the
    /// caller can keep using the legacy store and try again on the next launch. It must run before
    /// any `ModelContainer` opens either store.
    @discardableResult
    public static func migrateLegacyStoreIfNeeded(
        from legacyURL: URL,
        to sharedURL: URL,
        fileManager: FileManager = .default
    ) throws -> MigrationResult {
        if fileManager.fileExists(atPath: sharedURL.path(percentEncoded: false)) {
            return .alreadyShared
        }
        guard fileManager.fileExists(atPath: legacyURL.path(percentEncoded: false)) else {
            return .nothingToMove
        }

        let pairs = zip(storeFiles(for: legacyURL), storeFiles(for: sharedURL))
            .filter { fileManager.fileExists(atPath: $0.0.path(percentEncoded: false)) }

        try fileManager.createDirectory(at: sharedURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        var copied: [URL] = []
        do {
            // The SQLite file goes last, so a shared store only "exists" once everything is in place.
            for (source, destination) in pairs.reversed() {
                if fileManager.fileExists(atPath: destination.path(percentEncoded: false)) {
                    try fileManager.removeItem(at: destination)
                }
                try fileManager.copyItem(at: source, to: destination)
                copied.append(destination)
            }
        } catch {
            for url in copied { try? fileManager.removeItem(at: url) }
            throw error
        }

        for (source, _) in pairs { try? fileManager.removeItem(at: source) }
        return .moved
    }

    /// The store to open: the shared one (after moving any legacy store into it), or the legacy
    /// one when there is no app group or the move failed.
    public static func resolveStoreURL(fileManager: FileManager = .default) -> URL {
        guard let shared = sharedStoreURL(fileManager: fileManager) else { return legacyStoreURL }
        do {
            try migrateLegacyStoreIfNeeded(from: legacyStoreURL, to: shared, fileManager: fileManager)
            return shared
        } catch {
            return legacyStoreURL
        }
    }

    /// Opens the board's container at `url`.
    public static func makeContainer(at url: URL) throws -> ModelContainer {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let configuration = ModelConfiguration(url: url)
        return try ModelContainer(for: SavedEvent.self, configurations: configuration)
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
