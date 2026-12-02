# Noticeboard

Noticeboard turns the events you spot in the wild into a tidy personal board. Photograph a poster on a café wall, pick a screenshot of a flyer, or paste a WhatsApp message or a link, and Noticeboard uses Claude to pull out the title, date and time, venue, address, price, organiser and booking link. You check the details on a clear review screen, save the event to your board, and add it to your calendar in one tap. It is a small, complete SwiftUI app built the way a production app should be: a tested core package, structured AI output with careful failure handling, and a design system rather than default controls.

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

The screenshots are produced by the `ScreenshotTests` UI tests, so they always show the current build (see Testing).

## Features

- **Three ways in:** choose a photo with PhotosPicker, take one with the camera, or paste text or a single link.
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

**Privacy.** Images and text go only to the API the user configured, with their own key, and only when they ask Noticeboard to read something. The key is stored in the Keychain (`WhenUnlockedThisDeviceOnly`, never synced) and is never written to code, UserDefaults or this repository. In demo mode nothing leaves the device.

## Architecture

```
Noticeboard (app target, SwiftUI)
  DesignSystem/      tokens, cards, buttons, pills, date tile, artwork, field rows
  Features/          Board, Capture, Review, Detail, Settings
  Support/           AppSettings (@Observable), launch options, navigation styling, haptics
  Preview/           sample events and generated posters for #Preview and screenshots

UITests/             ScreenshotTests (XCUITest)

Packages/NoticeboardKit (Swift package, iOS 17 and macOS 14)
  Models/            ExtractedEvent, EventCategory, EventField, ExtractionSource
  Extraction/        EventExtractor, ClaudeRequestBuilder, ClaudeResponseParser,
                     ClaudeEventExtractor, DemoEventExtractor, DateNormaliser, EventTool
  Storage/           SavedEvent (@Model), EventDraft, BoardSections
  Support/           ImagePreparer, KeychainAPIKeyStore, WebPageReader,
                     LinkDetector, EventFormatting, EventKitCalendarService
```

The app target is deliberately thin. Everything that can be tested without a device lives in the package: request building, response parsing, date rules, grouping, drafts and image preparation. Views own presentation and animation only. State uses the Observation framework (`@Observable`), storage is SwiftData with poster images in external storage, and the whole project builds in the Swift 6 language mode with complete concurrency checking.

See [docs/DESIGN.md](docs/DESIGN.md) for the design system.

## Tech stack

- Swift 6, SwiftUI, iOS 17 or later
- Observation, SwiftData, PhotosUI, EventKit (write-only access), MapKit, ImageIO, Security (Keychain)
- Anthropic Messages API over `URLSession`, with no third party dependencies
- Swift Testing, with a `URLProtocol` stub so tests never touch the network
- XcodeGen for a reproducible project file, GitHub Actions for CI

## Getting started

1. Clone the repository and open `Noticeboard.xcodeproj` in Xcode 16 or later.
2. Choose the **Noticeboard** scheme and an iPhone simulator, then run.
3. The app starts in **demo mode**: captures return sample events so you can try every screen without a key.
4. To read real posters, create an API key in the Anthropic Console, open **Settings** in the app and paste it in. It is saved to the Keychain and demo mode switches off.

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

CI runs the package tests and an `xcodebuild` build for the iOS Simulator on every push.

### Screenshots

`UITests/ScreenshotTests.swift` walks Board, Event detail, Capture, the extracting state, Review, Settings and the empty board, in light and dark. It launches the app with debug only arguments: `-UseSampleBoard` (sample events in memory, demo notices hidden), `-UseEmptyBoard`, `-UIAppearanceDark`, `-AutoCaptureSamplePoster` (reads the sample poster without the photo picker) and `-FreezeExtraction` (holds the scan mid sweep). Each screen is attached to the test result and, when `SCREENSHOT_DIR` is set, written as a PNG:

```sh
TEST_RUNNER_SCREENSHOT_DIR="$PWD/docs/screenshots" xcodebuild test \
  -project Noticeboard.xcodeproj -scheme Noticeboard \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  CODE_SIGNING_ALLOWED=NO
```

## Roadmap

- Share extension, so a poster or link can be sent to Noticeboard from Photos, Safari or Messages.
- Several events from one source, such as a festival line up or a monthly listing.
- Reminders before an event, and recurring events.
- On device text recognition with Vision as a fast first pass before calling the API.
- Widgets for the next event on the board.
- Snapshot tests for the design system components, alongside the screenshot UI tests.

## Licence

MIT. Copyright 2026 Brass Lantern Studios Ltd. See [LICENSE](LICENSE).
