import Foundation
import NoticeboardKit

/// Friendly wording for anything that can go wrong between receiving a source and a draft.
/// Used by the capture sheet in the app and by the share extension.
enum CaptureErrorText {
    static func message(for error: Error) -> String {
        if let error = error as? ExtractionError { return error.errorDescription ?? "Something went wrong." }
        if error is ImagePreparer.Failure { return "That image could not be read." }
        if let error = error as? SharedItemReader.Failure {
            switch error {
            case .nothingToRead: return "There was nothing to read in that."
            case .unreadable: return "That could not be opened."
            }
        }
        if error is ShareSetupError { return "Open Noticeboard once first." }
        return "Something went wrong."
    }

    static func suggestion(for error: Error) -> String? {
        if let error = error as? ExtractionError { return error.recoverySuggestion }
        if error is ImagePreparer.Failure { return "Try a different photo." }
        if error is SharedItemReader.Failure { return "Share a photo of a poster, some text or a link to an event page." }
        if error is ShareSetupError {
            return "Noticeboard needs to move your board before the share sheet can add to it. Open the app, then share this again. If its Settings say sharing is not ready, free some storage and reopen the app first."
        }
        return "Please try again."
    }

    /// Whether trying the same thing again could help.
    static func canRetry(_ error: Error) -> Bool {
        !(error is ShareSetupError || error is SharedItemReader.Failure || error is ImagePreparer.Failure)
    }
}

/// The share extension found no board to save to: the app has not been opened since it was
/// installed or updated, so the board has not moved into the shared container yet.
struct ShareSetupError: Error {}
