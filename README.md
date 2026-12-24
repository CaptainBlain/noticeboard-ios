# Noticeboard

Noticeboard turns the events you spot in the wild into a tidy personal board. Photograph a poster on a café wall, pick a screenshot of a flyer, paste a WhatsApp message or a link, or share a poster straight from Photos or Safari, and Noticeboard uses Claude to pull out the title, date and time, venue, address, price, organiser and booking link. You check the details on a clear review screen, save the event to your board, and add it to your calendar in one tap. It is a small, complete SwiftUI app built the way a production app should be: a tested core package, structured AI output with careful failure handling, and a design system rather than default controls.

## Demo

A 48 second walk through: an empty board, a poster chosen and scanned, the review with its "Not found on the poster" hints, the saved event, and Add to Calendar with write-only access.

<p>
  <img src="docs/demo/noticeboard-demo.gif" alt="Noticeboard demo: scanning a poster, reviewing the details, saving the event and adding it to the calendar" width="320">
</p>

[Watch it as an MP4](docs/demo/noticeboard-demo.mp4). Recorded on an iPhone 17 Pro simulator by `tools/capture-demo-video.sh`, which drives the app with a UI test. The poster and the reading are the app's own samples, so no API key is needed.

## Screenshots

<p>
  <img src="docs/screenshots/board.png" width="180" alt="Board">
  <img src="docs/screenshots/detail.png" width="180" alt="Event detail">
  <img src="docs/screenshots/capture.png" width="180" alt="Capture sheet">
  <img src="docs/screenshots/extracting.png" width="180" alt="Reading a poster">
  <img src="docs/screenshots/review.png" width="180" alt="Review">
  <img src="docs/screenshots/settings.png" width="180" alt="Settings">
</p>

Dark mode, and the empty board:

<p>
  <img src="docs/screenshots/board-dark.png" width="180" alt="Board in dark mode">
  <img src="docs/screenshots/detail-dark.png" width="180" alt="Event detail in dark mode">
  <img src="docs/screenshots/review-dark.png" width="180" alt="Review in dark mode">
  <img src="docs/screenshots/empty.png" width="180" alt="Empty board">
</p>

Sharing a poster from Photos: the share extension reads it with the same scan, then offers a compact review.

<p>
  <img src="docs/screenshots/share-extracting.png" width="180" alt="Share extension reading a poster">
  <img src="docs/screenshots/share.png" width="180" alt="Share extension review">
  <img src="docs/screenshots/share-dark.png" width="180" alt="Share extension review in dark mode">
</p>

The screenshots are produced by the `ScreenshotTests` UI tests, so they always show the current build (see Testing).

## Features

- **Three ways in:** choose a photo with PhotosPicker, take one with the camera, or paste text or a single link.
- **Share from anywhere:** a share extension takes a poster from Photos, a page from Safari or text from Messages, reads it, and saves it to the board after a compact review of the title, date, venue and category.
- **Structured extraction with Claude:** title, start and end, venue, address, price, organiser, booking link, summary and category.
- **Honest review:** every field is editable, and anything the source did not contain is marked "Not found on the poster" rather than guessed. Notes from the model, and assumed years, are listed under "Worth checking".
- **A board that reads at a glance:** cards with a date tile, venue, category and the poster thumbnail (or generated category artwork), grouped into Upcoming and Past with sticky headers.
- **Event detail:** stretchy poster header, the facts, a MapKit snippet when the place can be found, booking link and share.
- **Add to Calendar:** uses write-only EventKit access, the narrowest permission available, and explains how to turn it on if it was refused.
- **Demo mode:** with no API key the app returns realistic sample events, so it can be explored straight away.
- **Built for everyone:** light and dark designs, Dynamic Type up to the largest accessibility sizes, VoiceOver labels on custom controls and Reduce Motion respected throughout.

## How the AI extraction works

Extraction lives in `NoticeboardKit` behind a small protocol:

```swift
public protocol EventExtractor: Sendable {
    func extract(from source: ExtractionSource, context: ExtractionContext) async throws -> ExtractedEvent
}
```

`ClaudeEventExtractor` calls the Anthropic Messages API directly with `URLSession` (model `claude-sonnet-5-5`). `DemoEventExtractor` returns deterministic samples.

**Structured output through tool use.** Each request defines one tool, `record_event`, whose JSON schema is the shape of the answer. The tool is marked `strict: true`, so the API validates the model's input against the schema: every field is required, nullable fields are typed `["string", "null"]`, `category` is an enum and `additionalProperties` is false. Current Sonnet models do not accept a forced `tool_choice`, so the request uses `{"type": "auto", "disable_parallel_tool_use": true}` and the system prompt tells the model to answer only by calling the tool once. The parser reads the `tool_use` block and ignores any text or thinking blocks around it.

**The prompt.** The system prompt gives the user's locale, time zone and today's date, so "03/04" and "this Saturday" are read the way the user would read them. It tells the model to use only what is in the source and to set anything else to null, never to invent a value. Dates are returned as `YYYY-MM-DD`, or `--MM-DD` when the source gives no year; the app then picks the next occurrence itself rather than letting the model guess. End times earlier than the start are treated as running past midnight.

**Images.** Photos are downsampled with ImageIO so the long edge is at most 1568 pixels, then JPEG encoded, lowering quality until they fit a 3.5 MB budget. They are sent as base64 image blocks alongside a short instruction.

**Links.** A pasted link is fetched directly from the phone, reduced to readable text (title, description metadata and body text, without scripts or styles) and sent as text.

**Failure handling.** Every failure maps to a typed `ExtractionError` with a friendly message and a suggestion:

| Situation | Behaviour |
| --- | --- |
| 429 rate limit | Waits for `retry-after` and retries (up to 2 times) if the wait is 20 seconds or less; otherwise tells the user how long to wait |
| 529 overloaded, 5xx, network errors | Exponential backoff, up to 2 retries |
| 401 or 403 | "Your Claude API key was not accepted", no retry |
| `stop_reason: "refusal"` | Reported with its category; the request opts into the API's server side fallback (`fallbacks: "default"`) first |
| No tool call, or invalid JSON | Reported as an unreadable reply |
| `stop_reason: "max_tokens"` | Reported as a cut short reply |
| `is_event: false` or nothing found | "We could not find an event in that" |
| Missing or blank fields | Become `nil` and are flagged on the review screen |

**Privacy.** Images and text go only to the API the user configured, with their own key, and only when they ask Noticeboard to read something. The key is stored in the Keychain (`WhenUnlockedThisDeviceOnly`, never synced), in the app group's access group so the share extension can read it, and is never written to code, UserDefaults or this repository. In demo mode nothing leaves the device.

## Architecture

```
App/                 the app target (SwiftUI)
  Features/          Board, Capture, Review, Detail, Settings
  Support/           AppSettings (@Observable), the debug share extension preview host

ShareExtension/      the share extension target: ShareViewController hosts the SwiftUI flow

Shared/              compiled into both the app and the extension
  DesignSystem/      tokens, cards, buttons, pills, date tile, artwork, field rows
  Colors.xcassets    every colour token, with its dark variant
  Capture/           the scan animation (ExtractingView) and friendly error text
  Share/             ShareModel and ShareRootView: open, read, compact review, save
  Support/           launch options, navigation styling, haptics
  Preview/           sample events and generated posters for #Preview and screenshots

UITests/             ScreenshotTests (XCUITest)

Packages/NoticeboardKit (Swift package, iOS 17 and macOS 14)
  Models/            ExtractedEvent, EventCategory, EventField, ExtractionSource
  Extraction/        EventExtractor, ClaudeRequestBuilder, ClaudeResponseParser,
                     ClaudeEventExtractor, DemoEventExtractor, DateNormaliser, EventTool
  Storage/           SavedEvent (@Model), EventDraft, BoardSections,
                     BoardStore (app group store and its one time move), BoardChangeSignal
  Support/           ImagePreparer, KeychainAPIKeyStore, APIKeyMigration, SharedItemReader,
                     WebPageReader, LinkDetector, EventFormatting, EventKitCalendarService
```

The app target is deliberately thin. Everything that can be tested without a device lives in the package: request building, response parsing, date rules, grouping, drafts and image preparation. Views own presentation and animation only. State uses the Observation framework (`@Observable`), storage is SwiftData with poster images in external storage, and the whole project builds in the Swift 6 language mode with complete concurrency checking.

See [docs/DESIGN.md](docs/DESIGN.md) for the design system.

### The share extension

`NoticeboardShare` accepts one image, plain text or one web link (`NSExtensionActivationRule`). It shows what was shared under the same scan animation as the app, runs the same extractor (the demo extractor when there is no key), then shows a compact review of the title, date, venue and category. Anything else that was read, such as the price or address, is saved too. Save plays a success haptic, confirms and closes.

- **One board, one key.** The app and the extension belong to the app group `group.com.brasslanternstudios.noticeboard`. The SwiftData store lives in the group container, and the API key is saved with the group as its Keychain access group (on iOS an app group identifier is also a valid access group, so no team prefix is needed).
- **Existing boards move once, safely.** Before the extension, the store sat in the app's own Application Support folder. On the first launch after updating, `BoardStore` copies the store, its WAL and SHM files and the external storage folder that holds poster images into a staging folder in the group container, renames them into place (the SQLite file last), and only then writes a `default.store.migrated` marker. Only the marker counts as "moved", so a copy cut short by a full disk or a killed app is simply redone from the untouched old store on the next launch. The old files are deleted only after a `ModelContainer` has opened the moved store. If the move fails, the app keeps using the board where it was and Settings says sharing is not ready and what to do. `APIKeyMigration` saves the key to the shared access group, reads it back, and only then deletes the old item. The extension saves only once the marker exists; before that it asks the user to open the app, so an old board is never left behind.
- **Light on memory.** Extensions have a tight memory limit, so a shared photo is downscaled by ImageIO straight from its file (`ImagePreparer.prepare(contentsOf:)`) before anything else happens, and the store is opened only when Save is tapped.
- **The board refreshes.** After saving, the extension sets a timestamp in the group's shared defaults. When the app returns to the foreground and sees a newer one, only the board list (the view that owns the `@Query`) is rebuilt, so it fetches again without popping a pushed event or closing an open sheet.
- **No suspended locks.** iOS terminates an app (`0xdead10cc`) that is suspended while holding a file lock in a shared container, and SQLite holds one while it writes. Every save in the app runs inside a short `UIApplication` background task (`saveKeepingAppAwake()`), and the extension's save finishes before it calls `completeRequest`.
- **A failed save loses nothing.** If saving from the extension fails, the review stays on screen with the user's edits and an inline message, and Save tries again.
- **Shared code.** The design system, the scan animation and the share flow live in `Shared/`, which both targets compile. That keeps one copy of the source without making every token and component `public`, and lets each target find the colours in its own bundle. A framework target would have meant a public API over the whole design system and bundle lookups for every colour, for code that only ever ships inside this one app.

## Tech stack

- Swift 6, SwiftUI, iOS 17 or later
- Observation, SwiftData, PhotosUI, EventKit (write-only access), MapKit, ImageIO, Security (Keychain)
- Anthropic Messages API over `URLSession`, with no third party dependencies
- Swift Testing, with a `URLProtocol` stub so tests never touch the network
- XcodeGen for a reproducible project file, GitHub Actions for CI

## Getting started

1. Clone the repository and open `Noticeboard.xcodeproj` in Xcode 16 or later.
2. Choose the **Noticeboard** scheme and an iPhone simulator, then run. To run on a device, choose your team for both the Noticeboard and NoticeboardShare targets; Xcode registers the app group for you.
3. The app starts in **demo mode**: captures return sample events so you can try every screen without a key.
4. To read real posters, create an API key in the Anthropic Console, open **Settings** in the app and paste it in. It is saved to the Keychain and demo mode switches off.
5. To try the share extension, open Photos (or Safari) on the simulator or a device, share a poster and choose **Noticeboard** in the share sheet. Open the app once first, so the board is ready in the shared container.

The project file is generated from `project.yml`. If you change the structure, run `xcodegen generate`.

## Testing

```sh
swift test --package-path Packages/NoticeboardKit
```

The package tests cover:

- **Request building:** endpoint, method, the `x-api-key`, `anthropic-version: 2023-06-01` and `content-type` headers, the strict tool definition and schema, `tool_choice`, the prompt's locale, time zone and date, and image versus text content blocks.
- **Response parsing** against fixtures: success, yearless dates, missing fields, refusal, rate limit, overloaded, authentication error, malformed JSON, no tool call, truncation and non events.
- **The extractor end to end** through a stubbed `URLSession`: retries after `retry-after`, giving up after the retry limit, backoff, and errors that must not be retried.
- **Date normalisation:** next occurrence for yearless dates, leap days, overnight events, multi day events and invalid input.
- **The demo extractor, board grouping, drafts, link detection, HTML reduction and image downscaling.**
- **Sharing:** moving the store into the app group (every file, external storage included, a failed copy, an existing shared store, a new install, and a moved store opening with its events), the API key move, the change signal, and reading shared images, links and text from `NSItemProvider`s.

CI runs the package tests and an `xcodebuild` build for the iOS Simulator on every push.

### Screenshots

`UITests/ScreenshotTests.swift` walks Board, Event detail, Capture, the extracting state, Review, Settings and the empty board, in light and dark. It launches the app with debug only arguments: `-UseSampleBoard` (sample events in memory, demo notices hidden), `-UseEmptyBoard`, `-UIAppearanceDark`, `-AutoCaptureSamplePoster` (reads the sample poster without the photo picker), `-FreezeExtraction` (holds the scan mid sweep) and `-ShowShareExtension` (presents the share extension's screen over the board with the sample poster, since XCUITest cannot drive the system share sheet). `testShareExtensionSavesToTheBoard` saves through that screen and checks it closes. Each screen is attached to the test result and, when `SCREENSHOT_DIR` is set, written as a PNG:

```sh
TEST_RUNNER_SCREENSHOT_DIR="$PWD/docs/screenshots" xcodebuild test \
  -project Noticeboard.xcodeproj -scheme Noticeboard \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  CODE_SIGNING_ALLOWED=NO
```

### Demo video

`UITests/DemoVideoTests.swift` walks capture, scan, review and Add to Calendar at a human pace. It is skipped in a normal test run. To record it again, with ffmpeg installed:

```sh
tools/capture-demo-video.sh <simulator-udid>
```

The test signals the start and end of the walk, and the script records the simulator in between with `simctl io recordVideo`, then writes the MP4 and the README GIF to `docs/demo/`. The debug only argument `-ChooseSamplePoster` makes "Choose a photo" read the sample poster, so the recording does not depend on the system photo picker or the simulator's library.

## Roadmap

- Several events from one source, such as a festival line up or a monthly listing.
- Reminders before an event, and recurring events.
- On device text recognition with Vision as a fast first pass before calling the API.
- Widgets for the next event on the board.
- Snapshot tests for the design system components, alongside the screenshot UI tests.

## Licence

MIT. Copyright 2026 Brass Lantern Studios Ltd. See [LICENSE](LICENSE).
