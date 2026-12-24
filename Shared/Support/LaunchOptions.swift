import Foundation

/// Debug only launch arguments used by the screenshot UI tests. Release builds ignore them all.
enum LaunchOptions {
    #if DEBUG
    private static let arguments = ProcessInfo.processInfo.arguments
    /// Shows the sample events from `PreviewData` in memory and hides demo mode notices.
    static let useSampleBoard = arguments.contains("-UseSampleBoard")
    /// Starts with an empty in-memory board.
    static let useEmptyBoard = arguments.contains("-UseEmptyBoard")
    /// Forces dark appearance.
    static let darkAppearance = arguments.contains("-UIAppearanceDark")
    /// Opening the capture sheet immediately reads the sample folk night poster.
    static let autoCaptureSamplePoster = arguments.contains("-AutoCaptureSamplePoster")
    /// "Choose a photo" reads the sample poster instead of opening the system photo picker, so the
    /// demo video can start from a tap.
    static let chooseSamplePoster = arguments.contains("-ChooseSamplePoster")
    /// Keeps the sample extraction running so the scanning state can be captured.
    static let freezeExtraction = arguments.contains("-FreezeExtraction")
    /// Shows the share extension's screen over the board with the sample poster, as it appears
    /// in the share sheet. XCUITest cannot drive a real share sheet, so screenshots use this.
    static let showShareExtension = arguments.contains("-ShowShareExtension")
    /// Makes the share extension preview's first save fail, to test the inline retry.
    static let failFirstShareSave = arguments.contains("-FailFirstShareSave")
    #else
    static let useSampleBoard = false
    static let useEmptyBoard = false
    static let darkAppearance = false
    static let autoCaptureSamplePoster = false
    static let chooseSamplePoster = false
    static let freezeExtraction = false
    static let showShareExtension = false
    static let failFirstShareSave = false
    #endif

    static var isScreenshotMode: Bool { useSampleBoard || useEmptyBoard || showShareExtension }
}
