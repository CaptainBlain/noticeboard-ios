import CoreGraphics
import Foundation
import ImageIO
import SwiftData
import Testing
import UniformTypeIdentifiers
@testable import NoticeboardKit

/// A fresh folder per test, removed afterwards.
private final class TemporaryFolder {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory.appending(path: "NoticeboardKitTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: url) }

    func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) }
}

private func makePNG(width: Int, height: Int) throws -> Data {
    let context = try #require(CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ))
    context.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.8, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    let image = try #require(context.makeImage())
    let data = NSMutableData()
    let destination = try #require(CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
    CGImageDestinationAddImage(destination, image, nil)
    #expect(CGImageDestinationFinalize(destination))
    return data as Data
}

private func longEdge(of jpeg: Data) throws -> Int {
    let source = try #require(CGImageSourceCreateWithData(jpeg as CFData, nil))
    let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
    return max(properties[kCGImagePropertyPixelWidth] as? Int ?? 0, properties[kCGImagePropertyPixelHeight] as? Int ?? 0)
}

@Suite("Shared board store")
struct BoardStoreTests {
    @Test func storeFilesIncludeLogsAndExternalStorage() {
        let store = URL(filePath: "/tmp/group/Library/Application Support/default.store")
        let names = BoardStore.storeFiles(for: store).map(\.lastPathComponent)
        #expect(names == ["default.store", "default.store-wal", "default.store-shm", ".default_SUPPORT"])
    }

    /// Writes a fake legacy store with every kind of file.
    private func makeLegacyStore(at legacy: URL, contents: String = "sqlite") throws {
        let files = BoardStore.storeFiles(for: legacy)
        try FileManager.default.createDirectory(at: legacy.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(contents.utf8).write(to: files[0])
        try Data("wal".utf8).write(to: files[1])
        try Data("shm".utf8).write(to: files[2])
        let external = files[3].appending(path: "_EXTERNAL_DATA")
        try FileManager.default.createDirectory(at: external, withIntermediateDirectories: true)
        try Data("poster".utf8).write(to: external.appending(path: "poster-1"))
    }

    @Test func copiesEveryFileAndMarksTheMoveComplete() throws {
        let folder = try TemporaryFolder()
        let legacy = folder.url.appending(path: "app/Application Support/default.store")
        let shared = folder.url.appending(path: "group/Library/Application Support/default.store")
        try makeLegacyStore(at: legacy)

        #expect(try BoardStore.migrateLegacyStoreIfNeeded(from: legacy, to: shared) == .moved)

        let sharedFiles = BoardStore.storeFiles(for: shared)
        #expect(try Data(contentsOf: sharedFiles[0]) == Data("sqlite".utf8))
        #expect(try Data(contentsOf: sharedFiles[1]) == Data("wal".utf8))
        #expect(try Data(contentsOf: sharedFiles[2]) == Data("shm".utf8))
        #expect(try Data(contentsOf: sharedFiles[3].appending(path: "_EXTERNAL_DATA/poster-1")) == Data("poster".utf8))
        #expect(BoardStore.isMigrated(shared))
        // The legacy store stays until the shared one has been opened.
        for file in BoardStore.storeFiles(for: legacy) { #expect(folder.exists(file)) }
        // No staging folder is left behind.
        let leftovers = try FileManager.default.contentsOfDirectory(atPath: shared.deletingLastPathComponent().path(percentEncoded: false))
        #expect(!leftovers.contains { $0.contains("staging") })

        // A second launch leaves everything alone.
        #expect(try BoardStore.migrateLegacyStoreIfNeeded(from: legacy, to: shared) == .alreadyShared)

        BoardStore.removeLegacyStore(at: legacy, sharedURL: shared)
        for file in BoardStore.storeFiles(for: legacy) { #expect(!folder.exists(file)) }
    }

    @Test func anInterruptedCopyIsRetriedFromTheLegacyStore() throws {
        let folder = try TemporaryFolder()
        let legacy = folder.url.appending(path: "legacy/default.store")
        let shared = folder.url.appending(path: "shared/default.store")
        try makeLegacyStore(at: legacy)

        // The second file copy fails, as if the disk filled up part way.
        #expect(throws: FailingFileManager.DiskFull.self) {
            try BoardStore.migrateLegacyStoreIfNeeded(from: legacy, to: shared, fileManager: FailingFileManager(failOnCopy: 2))
        }
        #expect(!BoardStore.isMigrated(shared))
        for file in BoardStore.storeFiles(for: legacy) { #expect(folder.exists(file)) }
        #expect(!folder.exists(shared))

        // The next launch starts again from the legacy store and completes.
        #expect(try BoardStore.migrateLegacyStoreIfNeeded(from: legacy, to: shared) == .moved)
        #expect(try Data(contentsOf: shared) == Data("sqlite".utf8))
        #expect(BoardStore.isMigrated(shared))
    }

    @Test func aCopyLeftWithoutTheMarkerIsReplaced() throws {
        let folder = try TemporaryFolder()
        let legacy = folder.url.appending(path: "legacy/default.store")
        let shared = folder.url.appending(path: "shared/default.store")
        try makeLegacyStore(at: legacy)
        // An earlier attempt was killed after moving a truncated store and a stray log into place.
        try FileManager.default.createDirectory(at: shared.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("trunc".utf8).write(to: shared)
        try FileManager.default.removeItem(at: BoardStore.storeFiles(for: legacy)[1])
        try Data("stale wal".utf8).write(to: BoardStore.storeFiles(for: shared)[1])

        #expect(try BoardStore.migrateLegacyStoreIfNeeded(from: legacy, to: shared) == .moved)
        #expect(try Data(contentsOf: shared) == Data("sqlite".utf8))
        #expect(!folder.exists(BoardStore.storeFiles(for: shared)[1]))
    }

    @Test func newInstallsHaveNothingToMove() throws {
        let folder = try TemporaryFolder()
        let shared = folder.url.appending(path: "shared/default.store")
        let result = try BoardStore.migrateLegacyStoreIfNeeded(from: folder.url.appending(path: "legacy/default.store"), to: shared)
        #expect(result == .nothingToMove)
        #expect(BoardStore.isMigrated(shared))
        #expect(!folder.exists(shared))
    }

    @Test func openingMovesTheBoardAndOnlyThenRemovesTheOldOne() throws {
        let folder = try TemporaryFolder()
        let legacy = folder.url.appending(path: "legacy/default.store")
        let shared = folder.url.appending(path: "shared/default.store")
        try insertEvent("Quiz night", at: legacy)

        let opened = try BoardStore.openBoard(legacyURL: legacy, sharedURL: shared)

        #expect(opened.url == shared)
        #expect(opened.problem == nil)
        let events = try ModelContext(opened.container).fetch(FetchDescriptor<SavedEvent>())
        #expect(events.map(\.title) == ["Quiz night"])
        #expect(events.first?.posterImage?.count == 300_000)
        #expect(!folder.exists(legacy))
    }

    @Test func aFailedMoveKeepsUsingTheOldBoardAndSaysSo() throws {
        let folder = try TemporaryFolder()
        let legacy = folder.url.appending(path: "legacy/default.store")
        let shared = folder.url.appending(path: "shared/default.store")
        try insertEvent("Quiz night", at: legacy)

        let opened = try BoardStore.openBoard(legacyURL: legacy, sharedURL: shared, fileManager: FailingFileManager(failOnCopy: 1))

        #expect(opened.url == legacy)
        #expect(opened.problem == .couldNotMove)
        #expect(try ModelContext(opened.container).fetch(FetchDescriptor<SavedEvent>()).map(\.title) == ["Quiz night"])
        #expect(!BoardStore.isMigrated(shared))
    }

    @Test func withoutAnAppGroupTheBoardStaysWhereItWas() throws {
        let folder = try TemporaryFolder()
        let legacy = folder.url.appending(path: "legacy/default.store")
        let opened = try BoardStore.openBoard(legacyURL: legacy, sharedURL: nil)
        #expect(opened.url == legacy)
        #expect(opened.problem == nil)
    }

    private func insertEvent(_ title: String, at url: URL) throws {
        let container = try BoardStore.makeContainer(at: url)
        let context = ModelContext(container)
        context.insert(SavedEvent(title: title, startDate: TestSupport.referenceDate, posterImage: Data(repeating: 7, count: 300_000)))
        try context.save()
    }

    @Test func changeSignalRoundTrips() throws {
        let suite = "NoticeboardKitTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let signal = BoardChangeSignal(defaults: defaults)
        #expect(signal.lastChange == nil)
        signal.markChanged(at: TestSupport.referenceDate)
        #expect(signal.lastChange == TestSupport.referenceDate)
    }
}

@Suite("Shared API key")
struct APIKeyMigrationTests {
    /// Records the order of calls across stores, and can refuse saves or lose what it saved.
    final class RecordingStore: APIKeyStoring, @unchecked Sendable {
        struct Refused: Error {}
        let name: String
        let log: Log
        var key: String?
        var refusesSaves = false
        var losesSaves = false

        final class Log: @unchecked Sendable { var entries: [String] = [] }

        init(_ name: String, key: String? = nil, log: Log) {
            self.name = name
            self.key = key
            self.log = log
        }

        func readKey() throws -> String? { key }
        func saveKey(_ key: String) throws {
            log.entries.append("\(name).save")
            if refusesSaves { throw Refused() }
            if !losesSaves { self.key = key }
        }
        func deleteKey() throws {
            log.entries.append("\(name).delete")
            key = nil
        }
    }

    @Test func savesAndChecksTheSharedKeyBeforeDeletingTheOldOne() throws {
        let log = RecordingStore.Log()
        let legacy = RecordingStore("legacy", key: "sk-ant-legacy", log: log)
        let shared = RecordingStore("shared", log: log)
        #expect(try APIKeyMigration.moveKeyIfNeeded(from: legacy, to: shared))
        #expect(log.entries == ["shared.save", "legacy.delete"])
        #expect(shared.key == "sk-ant-legacy")
        #expect(legacy.key == nil)
    }

    @Test func keepsTheOldKeyWhenSavingFails() throws {
        let log = RecordingStore.Log()
        let legacy = RecordingStore("legacy", key: "sk-ant-legacy", log: log)
        let shared = RecordingStore("shared", log: log)
        shared.refusesSaves = true
        #expect(throws: RecordingStore.Refused.self) {
            try APIKeyMigration.moveKeyIfNeeded(from: legacy, to: shared)
        }
        #expect(legacy.key == "sk-ant-legacy")
        #expect(!log.entries.contains("legacy.delete"))
    }

    @Test func keepsTheOldKeyWhenTheNewOneDoesNotReadBack() throws {
        let log = RecordingStore.Log()
        let legacy = RecordingStore("legacy", key: "sk-ant-legacy", log: log)
        let shared = RecordingStore("shared", log: log)
        shared.losesSaves = true
        #expect(throws: APIKeyMigration.Failure.verificationFailed) {
            try APIKeyMigration.moveKeyIfNeeded(from: legacy, to: shared)
        }
        #expect(legacy.key == "sk-ant-legacy")
    }

    @Test func keepsAnExistingSharedKeyAndClearsALeftoverOldOne() throws {
        let legacy = InMemoryAPIKeyStore(key: "sk-ant-old")
        let shared = InMemoryAPIKeyStore(key: "sk-ant-new")
        #expect(try !APIKeyMigration.moveKeyIfNeeded(from: legacy, to: shared))
        #expect(try shared.readKey() == "sk-ant-new")
        #expect(try legacy.readKey() == nil)
    }

    @Test func doesNothingWithoutAKey() throws {
        #expect(try !APIKeyMigration.moveKeyIfNeeded(from: InMemoryAPIKeyStore(), to: InMemoryAPIKeyStore()))
    }
}

/// A file manager whose Nth copy fails, to simulate a full disk part way through a move.
final class FailingFileManager: FileManager, @unchecked Sendable {
    struct DiskFull: Error {}
    private let failOnCopy: Int
    private var copies = 0

    init(failOnCopy: Int) {
        self.failOnCopy = failOnCopy
        super.init()
    }

    override func copyItem(at srcURL: URL, to dstURL: URL) throws {
        copies += 1
        if copies == failOnCopy { throw DiskFull() }
        try super.copyItem(at: srcURL, to: dstURL)
    }
}

@Suite("Shared items")
struct SharedItemReaderTests {
    private func textProvider(_ text: String) -> NSItemProvider {
        NSItemProvider(item: text as NSString, typeIdentifier: UTType.plainText.identifier)
    }

    private func urlProvider(_ string: String) -> NSItemProvider {
        NSItemProvider(object: URL(string: string)! as NSURL)
    }

    private func imageProvider() throws -> NSItemProvider {
        NSItemProvider(item: try makePNG(width: 3000, height: 2000) as NSData, typeIdentifier: UTType.png.identifier)
    }

    @Test func prefersAnImageThenALinkThenText() throws {
        let text = textProvider("Quiz night")
        let link = urlProvider("https://example.com/quiz")
        let image = try imageProvider()
        #expect(SharedItemReader.choose(from: [text, link, image])?.kind == .image)
        #expect(SharedItemReader.choose(from: [text, link])?.kind == .link)
        #expect(SharedItemReader.choose(from: [text])?.kind == .text)
        #expect(SharedItemReader.choose(from: []) == nil)
    }

    @Test func fileURLsAreNotTreatedAsWebLinks() {
        let file = NSItemProvider(object: URL(filePath: "/tmp/poster.pdf") as NSURL)
        #expect(SharedItemReader.choose(from: [file]) == nil)
    }

    @Test func readsAndDownscalesASharedImage() async throws {
        let item = try await SharedItemReader.read(from: [try imageProvider()])
        guard case .image(let jpeg) = item else {
            Issue.record("Expected an image, got \(item)")
            return
        }
        #expect(jpeg.prefix(2) == Data([0xFF, 0xD8]))
        #expect(try longEdge(of: jpeg) == ImagePreparer.maxPixelLength)
    }

    @Test func readsASharedPageLink() async throws {
        let item = try await SharedItemReader.read(from: [textProvider("Quiz night | The Crown"), urlProvider("https://example.com/quiz")])
        #expect(item == .link(URL(string: "https://example.com/quiz")!))
    }

    @Test func readsSharedText() async throws {
        let item = try await SharedItemReader.read(from: [textProvider("  Quiz night at the Crown, Friday 8pm  \n")])
        #expect(item == .text("Quiz night at the Crown, Friday 8pm"))
    }

    @Test func textThatIsJustALinkBecomesALink() async throws {
        let item = try await SharedItemReader.read(from: [textProvider("www.example.org/gig")])
        #expect(item == .link(URL(string: "https://www.example.org/gig")!))
    }

    @Test func emptyOrMissingInputIsReported() async throws {
        await #expect(throws: SharedItemReader.Failure.nothingToRead) {
            try await SharedItemReader.read(from: [textProvider("   ")])
        }
        await #expect(throws: SharedItemReader.Failure.nothingToRead) {
            try await SharedItemReader.read(from: [])
        }
    }

    @Test func classifiesLinksAndCapsText() throws {
        #expect(try SharedItemReader.item(fromLink: URL(string: "http://example.com")!) == .link(URL(string: "http://example.com")!))
        #expect(try SharedItemReader.item(fromLink: URL(string: "mailto:hello@example.com")!) == .text("mailto:hello@example.com"))
        #expect(throws: SharedItemReader.Failure.nothingToRead) {
            try SharedItemReader.item(fromLink: URL(filePath: "/tmp/a.txt"))
        }
        let long = String(repeating: "a b ", count: SharedItemReader.maxTextLength)
        guard case .text(let capped) = try SharedItemReader.item(fromText: long) else {
            Issue.record("Expected text")
            return
        }
        #expect(capped.count == SharedItemReader.maxTextLength)
    }

    @Test func preparesImagesStraightFromAFile() throws {
        let folder = try TemporaryFolder()
        let file = folder.url.appending(path: "poster.png")
        try makePNG(width: 2400, height: 3600).write(to: file)
        let jpeg = try ImagePreparer.prepare(contentsOf: file)
        #expect(try longEdge(of: jpeg) == ImagePreparer.maxPixelLength)
    }
}
