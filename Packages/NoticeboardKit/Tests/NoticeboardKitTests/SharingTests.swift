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

    @Test func movesTheLegacyStoreOnce() throws {
        let folder = try TemporaryFolder()
        let legacy = folder.url.appending(path: "app/Application Support/default.store")
        let shared = folder.url.appending(path: "group/Library/Application Support/default.store")
        let legacyFiles = BoardStore.storeFiles(for: legacy)
        try FileManager.default.createDirectory(at: legacy.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("sqlite".utf8).write(to: legacyFiles[0])
        try Data("wal".utf8).write(to: legacyFiles[1])
        try Data("shm".utf8).write(to: legacyFiles[2])
        let external = legacyFiles[3].appending(path: "_EXTERNAL_DATA")
        try FileManager.default.createDirectory(at: external, withIntermediateDirectories: true)
        try Data("poster".utf8).write(to: external.appending(path: "poster-1"))

        let result = try BoardStore.migrateLegacyStoreIfNeeded(from: legacy, to: shared)

        #expect(result == .moved)
        let sharedFiles = BoardStore.storeFiles(for: shared)
        #expect(try Data(contentsOf: sharedFiles[0]) == Data("sqlite".utf8))
        #expect(try Data(contentsOf: sharedFiles[1]) == Data("wal".utf8))
        #expect(try Data(contentsOf: sharedFiles[2]) == Data("shm".utf8))
        #expect(try Data(contentsOf: sharedFiles[3].appending(path: "_EXTERNAL_DATA/poster-1")) == Data("poster".utf8))
        for file in legacyFiles { #expect(!folder.exists(file)) }

        // A second launch leaves everything alone.
        #expect(try BoardStore.migrateLegacyStoreIfNeeded(from: legacy, to: shared) == .alreadyShared)
        #expect(folder.exists(shared))
    }

    @Test func leavesALegacyStoreAloneWhenTheSharedOneExists() throws {
        let folder = try TemporaryFolder()
        let legacy = folder.url.appending(path: "legacy/default.store")
        let shared = folder.url.appending(path: "shared/default.store")
        for url in [legacy, shared] {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(url.path().utf8).write(to: url)
        }
        #expect(try BoardStore.migrateLegacyStoreIfNeeded(from: legacy, to: shared) == .alreadyShared)
        #expect(folder.exists(legacy))
        #expect(try Data(contentsOf: shared) == Data(shared.path().utf8))
    }

    @Test func newInstallsHaveNothingToMove() throws {
        let folder = try TemporaryFolder()
        let result = try BoardStore.migrateLegacyStoreIfNeeded(
            from: folder.url.appending(path: "legacy/default.store"),
            to: folder.url.appending(path: "shared/default.store")
        )
        #expect(result == .nothingToMove)
        #expect(!folder.exists(folder.url.appending(path: "shared/default.store")))
    }

    @Test func aFailedCopyKeepsTheLegacyStoreAndLeavesNoPartialStore() throws {
        let folder = try TemporaryFolder()
        let legacy = folder.url.appending(path: "legacy/default.store")
        try FileManager.default.createDirectory(at: legacy.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("sqlite".utf8).write(to: legacy)
        try Data("wal".utf8).write(to: BoardStore.storeFiles(for: legacy)[1])
        // The destination's parent is a file, so creating the folder fails.
        let blocker = folder.url.appending(path: "blocked")
        try Data().write(to: blocker)
        let shared = blocker.appending(path: "default.store")

        #expect(throws: (any Error).self) {
            try BoardStore.migrateLegacyStoreIfNeeded(from: legacy, to: shared)
        }
        #expect(folder.exists(legacy))
        #expect(folder.exists(BoardStore.storeFiles(for: legacy)[1]))
    }

    @Test func aMovedStoreStillOpensWithItsEvents() throws {
        let folder = try TemporaryFolder()
        let legacy = folder.url.appending(path: "legacy/default.store")
        let shared = folder.url.appending(path: "shared/default.store")
        do {
            let container = try BoardStore.makeContainer(at: legacy)
            let context = ModelContext(container)
            context.insert(SavedEvent(title: "Quiz night", startDate: TestSupport.referenceDate, posterImage: Data(repeating: 7, count: 300_000)))
            try context.save()
        }

        #expect(try BoardStore.migrateLegacyStoreIfNeeded(from: legacy, to: shared) == .moved)

        let container = try BoardStore.makeContainer(at: shared)
        let events = try ModelContext(container).fetch(FetchDescriptor<SavedEvent>())
        #expect(events.map(\.title) == ["Quiz night"])
        #expect(events.first?.posterImage?.count == 300_000)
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
    /// Fails every save, to check the key survives a failed move.
    final class FailingStore: APIKeyStoring, @unchecked Sendable {
        struct Refused: Error {}
        func readKey() throws -> String? { nil }
        func saveKey(_ key: String) throws { throw Refused() }
        func deleteKey() throws {}
    }

    @Test func movesALegacyKeyIntoTheSharedStore() throws {
        let legacy = InMemoryAPIKeyStore(key: "sk-ant-legacy")
        let shared = InMemoryAPIKeyStore()
        #expect(try APIKeyMigration.moveKeyIfNeeded(from: legacy, to: shared))
        #expect(try shared.readKey() == "sk-ant-legacy")
        #expect(try legacy.readKey() == nil)
    }

    @Test func keepsAnExistingSharedKey() throws {
        let legacy = InMemoryAPIKeyStore(key: "sk-ant-old")
        let shared = InMemoryAPIKeyStore(key: "sk-ant-new")
        #expect(try !APIKeyMigration.moveKeyIfNeeded(from: legacy, to: shared))
        #expect(try shared.readKey() == "sk-ant-new")
    }

    @Test func doesNothingWithoutAKey() throws {
        #expect(try !APIKeyMigration.moveKeyIfNeeded(from: InMemoryAPIKeyStore(), to: InMemoryAPIKeyStore()))
    }

    @Test func putsTheKeyBackWhenSavingFails() throws {
        let legacy = InMemoryAPIKeyStore(key: "sk-ant-legacy")
        #expect(throws: FailingStore.Refused.self) {
            try APIKeyMigration.moveKeyIfNeeded(from: legacy, to: FailingStore())
        }
        #expect(try legacy.readKey() == "sk-ant-legacy")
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
