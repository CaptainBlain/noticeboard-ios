import XCTest

/// Walks the main screens in light and dark and saves a screenshot of each.
///
/// Screenshots are attached to the test result and, when `SCREENSHOT_DIR` is set, written there as PNGs.
/// Pass it through xcodebuild as `TEST_RUNNER_SCREENSHOT_DIR=/path/to/docs/screenshots`.
/// Set `TEST_RUNNER_SCREENSHOT_ONLY=board` to capture just the board.
final class ScreenshotTests: XCTestCase {
    private let timeout: TimeInterval = 15

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testLightScreenshots() throws {
        try captureAll(dark: false)
    }

    @MainActor
    func testDarkScreenshots() throws {
        try captureAll(dark: true)
    }

    @MainActor
    private func captureAll(dark: Bool) throws {
        // Board.
        var app = launch(["-UseSampleBoard"], dark: dark)
        XCTAssertTrue(app.buttons["AddEventButton"].waitForExistence(timeout: timeout))
        settle(1.5)
        snap("board", dark: dark)
        if ProcessInfo.processInfo.environment["SCREENSHOT_ONLY"] == "board" { return }

        // Detail of the event with a poster.
        let card = app.buttons["EventCard-Harbour Lights Folk Night"]
        XCTAssertTrue(card.waitForExistence(timeout: timeout))
        card.tap()
        XCTAssertTrue(app.buttons["AddToCalendarButton"].waitForExistence(timeout: timeout))
        settle(2.5)
        snap("detail", dark: dark)

        // Capture sheet.
        app = launch(["-UseSampleBoard"], dark: dark)
        app.buttons["AddEventButton"].tap()
        XCTAssertTrue(app.buttons["CameraOption"].waitForExistence(timeout: timeout))
        settle(1)
        snap("capture", dark: dark)

        // Settings.
        app = launch(["-UseSampleBoard"], dark: dark)
        app.buttons["SettingsButton"].tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: timeout))
        settle(1)
        snap("settings", dark: dark)

        // Empty board.
        app = launch(["-UseEmptyBoard"], dark: dark)
        XCTAssertTrue(app.buttons["AddFirstEventButton"].waitForExistence(timeout: timeout))
        settle(1.5)
        snap("empty", dark: dark)

        // Extracting, held mid scan.
        app = launch(["-UseSampleBoard", "-AutoCaptureSamplePoster", "-FreezeExtraction"], dark: dark)
        app.buttons["AddEventButton"].tap()
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: timeout))
        settle(2.2)
        snap("extracting", dark: dark)

        // Review of the sample poster.
        app = launch(["-UseSampleBoard", "-AutoCaptureSamplePoster"], dark: dark)
        app.buttons["AddEventButton"].tap()
        XCTAssertTrue(app.buttons["SaveButton"].waitForExistence(timeout: timeout))
        settle(1.5)
        snap("review", dark: dark)

        // The share extension, reading a poster shared from Photos. XCUITest cannot drive the
        // system share sheet, so the app presents the extension's screen itself.
        app = launch(["-ShowShareExtension", "-FreezeExtraction"], dark: dark)
        XCTAssertTrue(app.staticTexts["Add to Noticeboard"].waitForExistence(timeout: timeout))
        // Past the last status change, so the status line is not caught mid transition.
        settle(5)
        snap("share-extracting", dark: dark)

        // The share extension's compact review.
        app = launch(["-ShowShareExtension"], dark: dark)
        XCTAssertTrue(app.buttons["ShareSaveButton"].waitForExistence(timeout: timeout))
        settle(1.5)
        snap("share", dark: dark)
        app.terminate()
    }

    /// A failed save keeps the review and the user's edits on screen, and Save tries again.
    @MainActor
    func testShareExtensionSaveFailureKeepsEdits() throws {
        let app = launch(["-ShowShareExtension", "-FailFirstShareSave"], dark: false)
        let save = app.buttons["ShareSaveButton"]
        XCTAssertTrue(save.waitForExistence(timeout: timeout))
        let title = app.textFields.matching(NSPredicate(format: "value == %@", "Harbour Lights Folk Night")).firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: timeout))
        // Tap past the end of the text, so typing appends.
        title.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        title.typeText(" Extra")

        save.tap()
        XCTAssertTrue(app.staticTexts["ShareSaveError"].waitForExistence(timeout: timeout) || app.otherElements["ShareSaveError"].exists)
        XCTAssertTrue(save.exists)
        XCTAssertTrue(app.textFields.matching(NSPredicate(format: "value == %@", "Harbour Lights Folk Night Extra")).firstMatch.exists)

        save.tap()
        XCTAssertTrue(app.staticTexts["Saved to your board"].waitForExistence(timeout: timeout))
        app.terminate()
    }

    /// Saving from the share extension's screen confirms, closes and puts the event on the board.
    @MainActor
    func testShareExtensionSavesToTheBoard() throws {
        let app = launch(["-ShowShareExtension"], dark: false)
        let save = app.buttons["ShareSaveButton"]
        XCTAssertTrue(save.waitForExistence(timeout: timeout))
        // The compact review is filled in from the sample poster.
        let title = app.textFields.matching(NSPredicate(format: "value == %@", "Harbour Lights Folk Night")).firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: timeout))

        save.tap()
        XCTAssertTrue(app.staticTexts["Saved to your board"].waitForExistence(timeout: timeout))
        XCTAssertTrue(app.buttons["AddEventButton"].waitForExistence(timeout: timeout))
        XCTAssertFalse(save.exists)
        app.terminate()
    }

    @MainActor
    private func launch(_ arguments: [String], dark: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.terminate()
        // British English formats, whatever the simulator's own region is.
        app.launchArguments = arguments + ["-AppleLanguages", "(en-GB)", "-AppleLocale", "en_GB"] + (dark ? ["-UIAppearanceDark"] : [])
        app.launch()
        return app
    }

    private func settle(_ seconds: TimeInterval) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    @MainActor
    private func snap(_ name: String, dark: Bool) {
        let fileName = dark ? "\(name)-dark" : name
        let screenshot = XCUIScreen.main.screenshot()

        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = fileName
        attachment.lifetime = .keepAlways
        add(attachment)

        guard let directory = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"], !directory.isEmpty else { return }
        let url = URL(fileURLWithPath: directory).appendingPathComponent("\(fileName).png")
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try screenshot.pngRepresentation.write(to: url)
        } catch {
            XCTFail("Could not write \(url.path): \(error)")
        }
    }
}
