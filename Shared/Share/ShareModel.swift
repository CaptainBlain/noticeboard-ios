import Foundation
import NoticeboardKit
import Observation

/// Runs one share: open what was shared, read it, let the user check it, save it to the board.
///
/// The model knows nothing about the extension context or the store. The share extension and the
/// app's debug preview hand it a loader, an extractor and a save action.
@MainActor
@Observable
final class ShareModel {
    enum Phase: Equatable {
        /// Opening the shared item (and downscaling an image).
        case opening
        /// Reading the poster, text or page.
        case reading
        case review
        case saved
        case failed(message: String, suggestion: String?, canRetry: Bool)
    }

    typealias Loader = @Sendable () async throws -> SharedItem
    typealias Saver = @MainActor (EventDraft, CaptureSource, Data?) throws -> Void

    private(set) var phase: Phase = .opening
    var draft = EventDraft(start: .now)
    private(set) var poster: Data?
    private(set) var previewText: String?
    private(set) var source: CaptureSource = .photo
    /// Set when Save failed. The review stays on screen with the user's edits, and Save retries.
    private(set) var saveError: String?
    let isDemo: Bool

    private let load: Loader
    private let makeExtractor: () -> any EventExtractor
    private let saver: Saver
    private var task: Task<Void, Never>?
    /// Kept after the first load, so trying again does not reopen the shared item.
    private var item: SharedItem?

    init(isDemo: Bool, load: @escaping Loader, makeExtractor: @escaping () -> any EventExtractor, save: @escaping Saver) {
        self.isDemo = isDemo
        self.load = load
        self.makeExtractor = makeExtractor
        self.saver = save
    }

    var isPoster: Bool { source == .photo || source == .camera }

    /// Wording for the "not found" hints.
    var missingHint: String {
        switch source {
        case .photo, .camera: "Not found on the poster"
        case .text: "Not found in the text"
        case .link: "Not found on the page"
        }
    }

    func start() {
        task?.cancel()
        phase = item == nil ? .opening : .reading
        let extractor = makeExtractor()
        task = Task { [weak self, load] in
            do {
                guard let self else { return }
                let item: SharedItem
                if let loaded = self.item {
                    item = loaded
                } else {
                    item = try await load()
                    self.item = item
                }
                let input = try await self.prepare(item)
                let extracted = try await extractor.extract(from: input, context: .current())
                try Task.checkCancellation()
                self.draft = EventDraft(extracted: extracted)
                self.phase = .review
            } catch is CancellationError {
                return
            } catch {
                guard let self, !Task.isCancelled else { return }
                self.phase = .failed(
                    message: CaptureErrorText.message(for: error),
                    suggestion: CaptureErrorText.suggestion(for: error),
                    canRetry: CaptureErrorText.canRetry(error)
                )
            }
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
    }

    /// Saves the checked draft. Returns whether it worked. On failure the review stays on screen,
    /// edits and all, with `saveError` set, so tapping Save again retries.
    @discardableResult
    func save() -> Bool {
        do {
            try saver(draft, source, poster)
            saveError = nil
            phase = .saved
            return true
        } catch {
            saveError = "That could not be saved. Your changes are still here, so try again."
            return false
        }
    }

    private func prepare(_ item: SharedItem) async throws -> ExtractionSource {
        switch item {
        case .image(let jpeg):
            source = .photo
            poster = jpeg
            previewText = nil
            phase = .reading
            return .image(jpeg: jpeg)
        case .text(let text):
            source = .text
            previewText = text
            phase = .reading
            return .text(text)
        case .link(let url):
            source = .link
            previewText = url.host() ?? url.absoluteString
            phase = .reading
            let pageText = try await WebPageReader().read(url)
            return .webPage(url: url, text: pageText)
        }
    }
}
