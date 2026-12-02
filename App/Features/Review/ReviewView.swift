import NoticeboardKit
import SwiftUI

/// Check and edit what was read before saving. Fields arrive one card at a time, and anything the
/// source did not contain carries a gentle hint instead of a guess.
struct ReviewView: View {
    enum Mode {
        case create
        case edit
    }

    let payload: ReviewPayload
    let mode: Mode
    let onSave: (EventDraft) -> Void

    @State private var draft: EventDraft
    @State private var revealed = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var posterHeight = Size.thumbnailHeight * 2

    private let sectionCount = 6

    init(payload: ReviewPayload, mode: Mode, onSave: @escaping (EventDraft) -> Void) {
        self.payload = payload
        self.mode = mode
        self.onSave = onSave
        _draft = State(initialValue: payload.draft)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.l) {
                header.revealed(0, upTo: revealed)
                notices.revealed(1, upTo: revealed)
                basics.revealed(2, upTo: revealed)
                when.revealed(3, upTo: revealed)
                whereCard.revealed(4, upTo: revealed)
                details.revealed(5, upTo: revealed)
            }
            .padding(Spacing.screen)
        }
        .scrollDismissesKeyboard(.interactively)
        .paperBackground()
        .navigationTitle(mode == .create ? "Review" : "Edit event")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Palette.paper, for: .navigationBar)
        .safeAreaInset(edge: .bottom) { saveBar }
        .task { await reveal() }
    }

    // MARK: Sections

    @ViewBuilder
    private var header: some View {
        if mode == .create {
            HStack(alignment: .top, spacing: Spacing.l) {
                PosterArtwork(imageData: payload.poster, category: draft.category, cacheKey: payload.id.uuidString, targetLength: posterHeight)
                    .frame(width: posterHeight * 0.72, height: posterHeight)
                    .clipShape(.rect(cornerRadius: Radius.m, style: .continuous))
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Here is what we found")
                        .font(.nbTitle)
                        .foregroundStyle(Palette.ink)
                    Text("Check each field and fix anything that looks wrong.")
                        .font(.nbCallout)
                        .foregroundStyle(Palette.inkSecondary)
                }
            }
        }
    }

    @ViewBuilder
    private var notices: some View {
        VStack(spacing: Spacing.m) {
            if payload.isDemo, mode == .create {
                NoticeCard(
                    title: "Sample result",
                    message: "Demo mode is on, so this is a made up event. Add your Claude API key in Settings to read real posters.",
                    systemImage: "wand.and.stars"
                )
            }
            let checks = checkNotes
            if !checks.isEmpty {
                NoticeCard(title: "Worth checking", message: "", systemImage: "eye.fill", tint: Palette.caution, bullets: checks)
            }
        }
    }

    private var basics: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            FieldRow(label: "Title", systemImage: "textformat", text: $draft.title, prompt: "Add a title", isMissing: isMissing(.title), missingHint: payload.missingHint, capitalization: .words)
            CardDivider()
            VStack(alignment: .leading, spacing: Spacing.s) {
                Label("Category", systemImage: "square.grid.2x2")
                    .labelStyle(EyebrowLabelStyle())
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Spacing.s) {
                        ForEach(EventCategory.allCases) { category in
                            Button {
                                withAnimation(Motion.animation(Motion.snappy, reduceMotion: reduceMotion)) {
                                    draft.category = category
                                }
                            } label: {
                                Pill(category: category, isSelected: draft.category == category)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(category.displayName)
                            .accessibilityAddTraits(draft.category == category ? [.isButton, .isSelected] : .isButton)
                        }
                    }
                }
                .scrollClipDisabled()
            }
        }
        .card()
    }

    private var when: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Label("When", systemImage: "calendar")
                .labelStyle(EyebrowLabelStyle())
            if isMissing(.start) {
                Label(dateMissingHint, systemImage: "questionmark.circle")
                    .font(.caption)
                    .foregroundStyle(Palette.caution)
            }
            Toggle("All day", isOn: $draft.isAllDay.animation(Motion.animation(Motion.snappy, reduceMotion: reduceMotion)))
                .tint(Palette.accent)
            DatePicker("Starts", selection: $draft.start, displayedComponents: draft.isAllDay ? .date : [.date, .hourAndMinute])
            CardDivider()
            Toggle("Has an end", isOn: $draft.hasEnd.animation(Motion.animation(Motion.snappy, reduceMotion: reduceMotion)))
                .tint(Palette.accent)
            if draft.hasEnd {
                DatePicker("Ends", selection: $draft.end, in: draft.start..., displayedComponents: draft.isAllDay ? .date : [.date, .hourAndMinute])
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .font(.nbBody)
        .foregroundStyle(Palette.ink)
        .card()
    }

    private var whereCard: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            FieldRow(label: "Venue", systemImage: "building.2", text: $draft.venue, prompt: "Add a venue", isMissing: isMissing(.venue), missingHint: payload.missingHint, capitalization: .words)
            CardDivider()
            FieldRow(label: "Address", systemImage: "mappin.and.ellipse", text: $draft.address, prompt: "Add an address", isMissing: isMissing(.address), missingHint: payload.missingHint, axis: .vertical, contentType: .fullStreetAddress, capitalization: .words)
        }
        .card()
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            FieldRow(label: "Price", systemImage: "tag", text: $draft.price, prompt: "Add a price", isMissing: isMissing(.price), missingHint: payload.missingHint)
            CardDivider()
            FieldRow(label: "Organiser", systemImage: "person.crop.circle", text: $draft.organiser, prompt: "Add an organiser", isMissing: isMissing(.organiser), missingHint: payload.missingHint, capitalization: .words)
            CardDivider()
            FieldRow(label: "Booking link", systemImage: "link", text: $draft.bookingLink, prompt: "example.com/tickets", isMissing: isMissing(.bookingLink), missingHint: payload.missingHint, keyboard: .URL, contentType: .URL, capitalization: .never)
            CardDivider()
            FieldRow(label: "Summary", systemImage: "text.quote", text: $draft.summary, prompt: "A line about the event", isMissing: isMissing(.summary), missingHint: payload.missingHint, axis: .vertical)
        }
        .card()
    }

    private var saveBar: some View {
        VStack(spacing: Spacing.s) {
            if let message = draft.validationMessage {
                Text(message)
                    .font(.nbFootnote)
                    .foregroundStyle(Palette.inkSecondary)
                    .transition(.opacity)
            }
            Button {
                onSave(draft)
            } label: {
                Label(mode == .create ? "Save to board" : "Save changes", systemImage: "checkmark")
            }
            .buttonStyle(.primary)
            .disabled(!draft.canSave)
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.vertical, Spacing.m)
        .background(Palette.paper.opacity(0.96))
        .animation(Motion.animation(Motion.snappy, reduceMotion: reduceMotion), value: draft.validationMessage)
    }

    // MARK: Helpers

    private func isMissing(_ field: EventField) -> Bool {
        mode == .create && draft.missingFields.contains(field)
    }

    private var dateMissingHint: String {
        switch payload.source {
        case .photo, .camera: "No date found on the poster. Pick one below."
        case .text: "No date found in the text. Pick one below."
        case .link: "No date found on the page. Pick one below."
        }
    }

    private var checkNotes: [String] {
        guard mode == .create else { return [] }
        var notes = draft.notes.filter { $0 != DemoEventExtractor.demoNote }
        if draft.yearWasInferred {
            let day = draft.start.formatted(.dateTime.day().month(.wide).year())
            notes.insert("The year was not given, so we assumed the next one: \(day).", at: 0)
        }
        return notes
    }

    private func reveal() async {
        guard revealed < sectionCount else { return }
        if reduceMotion || mode == .edit {
            revealed = sectionCount
            return
        }
        for index in 1...sectionCount {
            withAnimation(Motion.gentle) { revealed = index }
            try? await Task.sleep(for: .seconds(Motion.stagger * 2))
        }
    }
}

private extension View {
    /// Fades and lifts a section in once the reveal counter passes its index.
    func revealed(_ index: Int, upTo revealed: Int) -> some View {
        let visible = index < revealed
        return opacity(visible ? 1 : 0)
            .offset(y: visible ? 0 : Spacing.l)
    }
}

#Preview("Review") {
    NavigationStack {
        ReviewView(payload: ReviewPayload(draft: EventDraft(extracted: PreviewData.extracted), poster: PreviewData.posterJPEG, source: .photo, isDemo: true), mode: .create) { _ in }
    }
}

#Preview("Review, dark") {
    NavigationStack {
        ReviewView(payload: ReviewPayload(draft: EventDraft(extracted: PreviewData.extracted), poster: nil, source: .text, isDemo: false), mode: .create) { _ in }
    }
    .preferredColorScheme(.dark)
}

#Preview("Review, accessibility text") {
    NavigationStack {
        ReviewView(payload: ReviewPayload(draft: EventDraft(extracted: PreviewData.extracted), poster: PreviewData.posterJPEG, source: .photo, isDemo: false), mode: .create) { _ in }
    }
    .dynamicTypeSize(.accessibility3)
}
