import XCTest

/// Walks capture, scan, review and Add to Calendar at a human pace for the README demo video.
///
/// `tools/capture-demo-video.sh` runs this and records the simulator. The two talk through files in
/// `RECORD_DIR`: the test writes `start` and waits for `recording`, then writes `stop` at the end.
/// Without `RECORD_DIR` the test is skipped, so it never slows a normal run.
final class DemoVideoTests: XCTestCase {
    private let timeout: TimeInterval = 15

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testDemoVideo() throws {
        guard let path = ProcessInfo.processInfo.environment["RECORD_DIR"], !path.isEmpty else {
            throw XCTSkip("Set TEST_RUNNER_RECORD_DIR, or run tools/capture-demo-video.sh")
        }
        let directory = URL(fileURLWithPath: path)

        let app = XCUIApplication()
        app.launchArguments = ["-UseEmptyBoard", "-ChooseSamplePoster", "-AppleLanguages", "(en-GB)", "-AppleLocale", "en_GB"]
        app.launch()
        let addFirst = app.buttons["AddFirstEventButton"]
        XCTAssertTrue(addFirst.waitForExistence(timeout: timeout))
        pause(1.5)

        try signal("start", in: directory)
        try wait(for: "recording", in: directory)
        pause(1.5)

        // Capture: an empty board, then a poster from the library.
        addFirst.tap()
        let photo = app.buttons["PhotoOption"]
        XCTAssertTrue(photo.waitForExistence(timeout: timeout))
        pause(1.8)
        photo.tap()

        // Scan, then review what was read, down to the fields the poster did not have.
        let save = app.buttons["SaveButton"]
        XCTAssertTrue(save.waitForExistence(timeout: timeout))
        pause(2.5)
        scrollUp(app)
        pause(1.8)
        scrollUp(app)
        pause(1.8)
        save.tap()

        // The new card on the board, and its detail.
        let card = app.buttons["EventCard-Harbour Lights Folk Night"]
        XCTAssertTrue(card.waitForExistence(timeout: timeout))
        pause(2)
        card.tap()

        // Add to Calendar, allowing write-only access the first time.
        let calendar = app.buttons["AddToCalendarButton"]
        XCTAssertTrue(calendar.waitForExistence(timeout: timeout))
        pause(2)
        calendar.tap()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.alerts.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Allow'")).firstMatch
        if allow.waitForExistence(timeout: 4) {
            pause(1.8)
            allow.tap()
        }
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label == 'Added to Calendar'")).firstMatch.waitForExistence(timeout: timeout))
        pause(2.5)

        // Down the page and back. The recorder drops its last frames when the screen is still, so
        // ending on movement keeps the "Added to Calendar" moment above in the video.
        scrollUp(app)
        pause(2)
        scrollDown(app)
        pause(1.5)
        scrollUp(app)
        pause(1)

        try signal("stop", in: directory)
        try wait(for: "done", in: directory)
    }

    @MainActor
    private func scrollUp(_ app: XCUIApplication) {
        drag(app, from: 0.7, to: 0.3)
    }

    @MainActor
    private func scrollDown(_ app: XCUIApplication) {
        drag(app, from: 0.4, to: 0.8)
    }

    /// A slow drag, so scrolling reads as a person's gesture.
    @MainActor
    private func drag(_ app: XCUIApplication, from: CGFloat, to: CGFloat) {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: from))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: to))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: 500, thenHoldForDuration: 0.1)
    }

    private func pause(_ seconds: TimeInterval) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    private func signal(_ name: String, in directory: URL) throws {
        try Data().write(to: directory.appendingPathComponent(name))
    }

    private func wait(for name: String, in directory: URL) throws {
        let file = directory.appendingPathComponent(name).path
        let deadline = Date().addingTimeInterval(20)
        while !FileManager.default.fileExists(atPath: file) {
            guard Date() < deadline else { return XCTFail("The recorder never wrote \(name)") }
            pause(0.1)
        }
    }
}
