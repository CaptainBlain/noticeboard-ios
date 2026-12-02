# Noticeboard design system

Noticeboard should feel like a well printed listings page pinned to a warm cork board: editorial type, calm neutrals and one confident colour. Everything the views draw comes from the tokens and components below, in `Shared/DesignSystem`, which the app and the share extension both compile. Views do not use raw numbers or colours.

## Principles

1. **One accent, used with intent.** Vermilion marks the action you are most likely to take, the month on a date tile and the scan line while reading. Everything else stays neutral, so the accent always means something.
2. **Warm, not white.** Screens sit on a paper tone and content sits on slightly lighter cards. This gives depth without heavy shadows and makes poster images feel at home.
3. **Editorial headings, plain reading.** Titles use the system serif (New York); body text, labels and controls use SF. The pairing reads as considered without a bundled font to license or maintain.
4. **Say what is uncertain.** The review screen never hides a gap. Missing values carry a gentle amber hint, and assumptions are listed under "Worth checking".
5. **Motion explains, never decorates.** Animations show progress (the scan line, the phased status), arrival (fields fading in) and continuity (zoom from card to detail). All of it switches off with Reduce Motion.

## Colour tokens

All colours live in `Shared/Colors.xcassets` with a designed dark variant, and are reached through `Palette`.

| Token | Light | Dark | Use |
| --- | --- | --- | --- |
| `accent` (AccentColor) | `#C2452D` | `#F0805F` | Primary buttons, date tile month, selection, scan line |
| `onAccent` | `#FFFFFF` | `#1A0F0B` | Text and icons on the accent |
| `paper` | `#F6F1E8` | `#13110E` | Screen backgrounds, sticky headers |
| `surface` | `#FFFDF9` | `#1F1C18` | Cards |
| `surfaceSunken` | `#EFE8DC` | `#2A2621` | Date tiles, text inputs |
| `ink` | `#1E1A16` | `#F4EEE4` | Primary text |
| `inkSecondary` | `#6B6157` | `#A89E92` | Supporting text, eyebrow labels |
| `inkTertiary` | `#9A9084` | `#7A7066` | Placeholders, icons in metadata |
| `hairline` | `#E3DACB` | `#34302A` | Card borders and dividers |
| `success` | `#2F7D5B` | `#5FC49A` | Saved key, success states |
| `caution` | `#A86A12` | `#E8B04B` | "Not found" hints, demo mode |
| `danger` | `#B3261E` | `#F2827A` | Errors and destructive actions |

Each `EventCategory` also has a muted colour (`CategoryMusic`, `CategoryFood` and so on) used for pills and generated artwork. In dark mode they lift in lightness so they keep their contrast on the dark paper.

## Typography

| Token | Definition | Use |
| --- | --- | --- |
| `nbDisplay` | Large Title, serif, bold | Screen headings, event title on detail |
| `nbTitle` | Title 2, serif, semibold | Section openers, empty state |
| `nbHeadline` | Headline, serif, semibold | Card titles, option titles, status line |
| `nbBody`, `nbCallout`, `nbFootnote` | SF text styles | Reading text and metadata |
| `nbEyebrow` | Caption, semibold, expanded width, upper case, tracked | Field labels and section headers |
| `nbDateNumber` | Title, serif, bold, monospaced digits | The day on a date tile |
| `nbDateMonth` | Caption 2, heavy, expanded | The month on a date tile |

Navigation bar titles are set to the same serif in `NavigationBarStyle`. Every style is a Dynamic Type text style, so all text scales.

## Spacing, radius and size

- **Spacing** (`Spacing`) is a 4 point scale: `xxs 2`, `xs 4`, `s 8`, `m 12`, `l 16`, `xl 24`, `xxl 32`, `xxxl 48`, with `screen 20` for side margins.
- **Radius** (`Radius`): `s 8` inputs, `m 14` tiles and thumbnails, `l 22` cards, `xl 32` the detail sheet edge. All corners are continuous.
- **Size** (`Size`) holds fixed dimensions such as the date tile width, thumbnail and header heights. Components read them through `@ScaledMetric`, so they grow with the user's text size.
- **Elevation** keeps shadows soft: cards use a 6 percent black shadow, floating elements 16 percent.
- **Motion** defines `snappy` and `gentle` springs, a stagger interval, and `Motion.animation(_:reduceMotion:)`, which returns `nil` when Reduce Motion is on.

## Components

| Component | What it is |
| --- | --- |
| `card()` | The standard container: surface fill, hairline border, soft shadow, continuous corners |
| `SectionHeader` | Sticky eyebrow header with a count, on the paper colour |
| `PrimaryButtonStyle`, `SecondaryButtonStyle`, `FloatingButtonStyle` | The three button weights. Each springs on press and keeps a 44 point minimum target |
| `Pill` | Capsule label for categories and statuses, with a selected state |
| `DateTile` | Calendar leaf with month and day, read by VoiceOver as a full date |
| `CategoryArtwork` | Generated art for events without a poster: category gradient with an oversized, rotated symbol |
| `PosterArtwork` | Shows the captured poster, decoded and downsampled off the main thread and cached, or falls back to `CategoryArtwork` |
| `EventCard` | The board card. Switches from a row to a stacked layout at accessibility text sizes and reads as one VoiceOver element |
| `FieldRow` | Labelled text field with the "Not found on the poster" hint when the source had no value |
| `NoticeCard` | Tinted message card for demo mode, notes and errors |
| `InfoRow`, `CardDivider` | Facts on the detail screen and the rule between them |
| `BoardHeader` | The board masthead: today's date as an accent eyebrow over the serif wordmark, with a round Settings button |
| `FlowLayout` | A wrapping layout, used so every category pill is visible on the review screen |
| `bottomBarBackground()` | Paper behind a pinned bottom bar, down through the home indicator, with a short fade above |
| `zoomSource`, `zoomDestination` | Card to detail zoom transition on iOS 18, standard push on iOS 17 |

Every component and screen has `#Preview`s in light, dark and a large accessibility text size.

## Screens

- **Board:** a serif masthead with today's date, cards grouped into Upcoming and Past with pinned headers, and a floating "Add event" button over a paper fade so it never sits on top of text. In demo mode a notice links to Settings. The empty state is a small composition of pinned notes that drifts gently, with one clear call to action.
- **Capture:** a sheet with three large options and a short tip. While reading, the whole poster (or pasted text) is shown at its own proportions with a sweeping scan line and a status line that steps through "Reading the poster", "Finding the date", "Looking for the venue" and "Checking the details".
- **Review:** cards fade in one after another. Categories are picked from pills that wrap onto as many rows as they need. Save gives a success haptic and closes the sheet.
- **Detail:** a stretchy header that shows the whole poster floating over a blurred copy of itself (or full bleed category artwork), with a scrim for the status bar and the content sheet overlapping it, Add to Calendar as the primary action, a quiet map with points of interest hidden, and secondary booking and share buttons.
- **Share extension:** the same paper, serif title and scan as the capture sheet. The shared poster (or text, or the page's host) is read under the sweeping scan line, then a compact review shows a poster thumbnail, Title, When and Venue in one card and the category pills in another, with a note that the other details are saved too. Save to board sits in the same pinned bottom bar as the full review, plays a success haptic and shows "Saved to your board" before the sheet closes. Errors use a danger `NoticeCard` with Try again where retrying can help.
- **Settings:** the current mode, the API key in a secure field with a masked view once saved, privacy and about.

## Accessibility checklist

- Text uses Dynamic Type styles throughout; fixed sizes use `@ScaledMetric`.
- Cards, options and info rows combine into single VoiceOver elements with useful labels and hints.
- Decorative artwork and icons are hidden from VoiceOver.
- Reduce Motion removes the scan line, staggered reveals, drifting artwork and press scaling.
- Colour is never the only signal: missing fields carry an icon and text, and states change their label as well as their colour.
