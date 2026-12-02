import NoticeboardKit
import Observation
import SwiftUI

/// What the review screen needs: the prefilled draft plus where it came from.
struct ReviewPayload: Hashable, Identifiable {
    let id = UUID()
    var draft: EventDraft
    var poster: Data?
    var source: CaptureSource
    var isDemo: Bool

    /// Wording for the "not found" hints.
    var missingHint: String {
        switch source {
        case .photo, .camera: "Not found on the poster"
        case .text: "Not found in the text"
        case .link: "Not found on the page"
        }
    }
}

enum CaptureRoute: Hashable {
    case paste
    case review(ReviewPayload)
}

/// Runs one capture from input to a reviewable draft.
@MainActor
@Observable
final class CaptureModel {
    enum Phase: Equatable {
        case choosing
        case working
        case failed(message: String, suggestion: String?)
    }

    var phase: Phase = .choosing
    var path: [CaptureRoute] = []
    /// Shown while working: the poster image, or a snippet of text.
    private(set) var previewImage: Data?
    private(set) var previewText: String?
    private(set) var source: CaptureSource = .photo

    private var task: Task<Void, Never>?
    private var retry: (() -> Void)?

    func startImage(_ loadData: @escaping @Sendable () async throws -> Data, source: CaptureSource, extractor: any EventExtractor, isDemo: Bool) {
        run(source: source, previewText: nil, extractor: extractor, isDemo: isDemo) { [weak self] in
            let raw = try await loadData()
            let jpeg = try await Task.detached(priority: .userInitiated) {
                try ImagePreparer.prepare(raw)
            }.value
            self?.previewImage = jpeg
            return (.image(jpeg: jpeg), jpeg)
        }
    }

    func startText(_ text: String, extractor: any EventExtractor, isDemo: Bool) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = LinkDetector.singleLink(in: trimmed) {
            run(source: .link, previewText: url.host() ?? url.absoluteString, extractor: extractor, isDemo: isDemo) {
                let pageText = try await WebPageReader().read(url)
                return (.webPage(url: url, text: pageText), nil)
            }
        } else {
            run(source: .text, previewText: trimmed, extractor: extractor, isDemo: isDemo) {
                (.text(trimmed), nil)
            }
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
        phase = .choosing
    }

    func tryAgain() {
        retry?()
    }

    private func run(
        source: CaptureSource,
        previewText: String?,
        extractor: any EventExtractor,
        isDemo: Bool,
        prepare: @escaping @MainActor () async throws -> (ExtractionSource, Data?)
    ) {
        retry = { [weak self] in
            self?.run(source: source, previewText: previewText, extractor: extractor, isDemo: isDemo, prepare: prepare)
        }
        task?.cancel()
        self.source = source
        self.previewText = previewText
        if source == .text || source == .link { previewImage = nil }
        path = []
        phase = .working

        task = Task { [weak self] in
            do {
                let (input, poster) = try await prepare()
                let context = ExtractionContext.current()
                let extracted = try await extractor.extract(from: input, context: context)
                try Task.checkCancellation()
                guard let self else { return }
                let payload = ReviewPayload(draft: EventDraft(extracted: extracted), poster: poster, source: source, isDemo: isDemo)
                self.phase = .choosing
                self.path = [.review(payload)]
            } catch is CancellationError {
                return
            } catch {
                guard let self, !Task.isCancelled else { return }
                self.phase = .failed(message: Self.message(for: error), suggestion: Self.suggestion(for: error))
            }
        }
    }

    static func message(for error: Error) -> String {
        if let error = error as? ExtractionError { return error.errorDescription ?? "Something went wrong." }
        if error is ImagePreparer.Failure { return "That image could not be read." }
        return "Something went wrong."
    }

    static func suggestion(for error: Error) -> String? {
        if let error = error as? ExtractionError { return error.recoverySuggestion }
        if error is ImagePreparer.Failure { return "Try a different photo." }
        return "Please try again."
    }
}
