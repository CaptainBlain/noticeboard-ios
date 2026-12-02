import NoticeboardKit
import SwiftUI

/// The share extension's screen: the shared poster or text being read, a compact review, and Save.
/// It is the same UI whether it runs in the extension or in the app's debug preview.
struct ShareRootView: View {
    @State var model: ShareModel
    /// Called once the event is saved and the success haptic has played.
    let onFinish: () -> Void
    let onCancel: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var saveFeedback = FeedbackTrigger()
    @State private var didStart = false

    var body: some View {
        NavigationStack {
            ScrollView {
                Group {
                    switch model.phase {
                    case .opening:
                        opening
                    case .reading:
                        ExtractingView(image: model.poster, text: model.previewText, isPoster: model.isPoster, onCancel: nil)
                    case .review:
                        ShareReviewView(model: model)
                    case .saved:
                        saved
                    case .failed(let message, let suggestion, let canRetry):
                        failure(message: message, suggestion: suggestion, canRetry: canRetry)
                    }
                }
                .transition(.opacity)
                .animation(Motion.animation(Motion.gentle, reduceMotion: reduceMotion), value: model.phase)
            }
            .scrollDismissesKeyboard(.interactively)
            .paperBackground()
            .navigationTitle("Add to Noticeboard")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: cancel)
                        .disabled(model.phase == .saved)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if model.phase == .review { saveBar }
            }
        }
        .tint(Palette.accent)
        .sensoryFeedback(.success, trigger: saveFeedback)
        .task {
            guard !didStart else { return }
            didStart = true
            model.start()
        }
    }

    // MARK: States

    private var opening: some View {
        VStack(spacing: Spacing.m) {
            ProgressView()
                .tint(Palette.accent)
            Text("Opening what you shared")
                .font(.nbHeadline)
                .foregroundStyle(Palette.ink)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, Spacing.xxxl)
        .padding(Spacing.screen)
        .accessibilityElement(children: .combine)
    }

    private var saved: some View {
        VStack(spacing: Spacing.m) {
            Image(systemName: "checkmark.circle.fill")
                .font(.largeTitle)
                .foregroundStyle(Palette.success)
                .accessibilityHidden(true)
            Text("Saved to your board")
                .font(.nbTitle)
                .foregroundStyle(Palette.ink)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, Spacing.xxxl)
        .padding(Spacing.screen)
        .accessibilityElement(children: .combine)
    }

    private func failure(message: String, suggestion: String?, canRetry: Bool) -> some View {
        VStack(spacing: Spacing.m) {
            NoticeCard(title: message, message: suggestion ?? "", systemImage: "exclamationmark.triangle.fill", tint: Palette.danger)
            if canRetry {
                Button("Try again", systemImage: "arrow.clockwise", action: model.start)
                    .buttonStyle(.primary)
            }
            Button("Close", action: cancel)
                .buttonStyle(.secondary)
        }
        .padding(Spacing.screen)
    }

    private var saveBar: some View {
        VStack(spacing: Spacing.s) {
            if let saveError = model.saveError {
                Label(saveError, systemImage: "exclamationmark.triangle.fill")
                    .font(.nbFootnote)
                    .foregroundStyle(Palette.danger)
                    .transition(.opacity)
                    .accessibilityIdentifier("ShareSaveError")
            } else if let message = model.draft.validationMessage {
                Text(message)
                    .font(.nbFootnote)
                    .foregroundStyle(Palette.inkSecondary)
                    .transition(.opacity)
            }
            Button {
                save()
            } label: {
                Label("Save to board", systemImage: "checkmark")
            }
            .buttonStyle(.primary)
            .disabled(!model.draft.canSave)
            .accessibilityIdentifier("ShareSaveButton")
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.vertical, Spacing.m)
        .bottomBarBackground()
        .animation(Motion.animation(Motion.snappy, reduceMotion: reduceMotion), value: model.draft.validationMessage)
        .animation(Motion.animation(Motion.snappy, reduceMotion: reduceMotion), value: model.saveError)
    }

    // MARK: Actions

    private func cancel() {
        model.cancel()
        onCancel()
    }

    private func save() {
        guard model.save() else {
            if let saveError = model.saveError {
                AccessibilityNotification.Announcement(saveError).post()
            }
            return
        }
        saveFeedback.fire()
        Task {
            // Long enough to see the confirmation and feel the haptic before the sheet goes.
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 900 : 700))
            onFinish()
        }
    }
}

/// The compact review: title, date, venue and category. Everything else that was read, such as the
/// price or address, is saved too and can be edited in the app.
struct ShareReviewView: View {
    @Bindable var model: ShareModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var posterHeight = Size.thumbnailHeight

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            header

            if model.isDemo {
                NoticeCard(
                    title: "Sample result",
                    message: "Demo mode is on, so this is a made up event. Add your Claude API key in the Noticeboard app to read real posters.",
                    systemImage: "wand.and.stars"
                )
            }

            VStack(alignment: .leading, spacing: Spacing.m) {
                FieldRow(label: "Title", systemImage: "textformat", text: $model.draft.title, prompt: "Add a title", isMissing: isMissing(.title), missingHint: model.missingHint, capitalization: .words)
                CardDivider()
                when
                CardDivider()
                FieldRow(label: "Venue", systemImage: "building.2", text: $model.draft.venue, prompt: "Add a venue", isMissing: isMissing(.venue), missingHint: model.missingHint, capitalization: .words)
            }
            .card()

            VStack(alignment: .leading, spacing: Spacing.s) {
                Label("Category", systemImage: "square.grid.2x2")
                    .labelStyle(EyebrowLabelStyle())
                FlowLayout {
                    Group {
                        ForEach(EventCategory.allCases) { category in
                            Button {
                                withAnimation(Motion.animation(Motion.snappy, reduceMotion: reduceMotion)) {
                                    model.draft.category = category
                                }
                            } label: {
                                Pill(category: category, isSelected: model.draft.category == category)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(category.displayName)
                            .accessibilityAddTraits(model.draft.category == category ? [.isButton, .isSelected] : .isButton)
                        }
                    }
                }
            }
            .card()

            Label("Anything else we found, such as the price or address, is saved too. You can edit it on your board.", systemImage: "info.circle")
                .font(.nbFootnote)
                .foregroundStyle(Palette.inkSecondary)
        }
        .padding(Spacing.screen)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: Spacing.l) {
            PosterArtwork(imageData: model.poster, category: model.draft.category, cacheKey: "share-\(model.poster?.count ?? 0)", targetLength: posterHeight)
                .frame(width: posterHeight * Size.posterAspect, height: posterHeight)
                .clipShape(.rect(cornerRadius: Radius.m, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("Here is what we found")
                    .font(.nbTitle)
                    .foregroundStyle(Palette.ink)
                Text("Check the details, then save.")
                    .font(.nbCallout)
                    .foregroundStyle(Palette.inkSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var when: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Label("When", systemImage: "calendar")
                .labelStyle(EyebrowLabelStyle())
            if isMissing(.start) {
                Label(dateMissingHint, systemImage: "questionmark.circle")
                    .font(.caption)
                    .foregroundStyle(Palette.caution)
            }
            DatePicker("Starts", selection: $model.draft.start, displayedComponents: model.draft.isAllDay ? .date : [.date, .hourAndMinute])
                .font(.nbBody)
                .foregroundStyle(Palette.ink)
        }
    }

    private func isMissing(_ field: EventField) -> Bool {
        model.draft.missingFields.contains(field)
    }

    private var dateMissingHint: String {
        switch model.source {
        case .photo, .camera: "No date found on the poster. Pick one below."
        case .text: "No date found in the text. Pick one below."
        case .link: "No date found on the page. Pick one below."
        }
    }
}

#if DEBUG
extension ShareModel {
    /// A model that reads the sample poster, for previews and screenshot runs.
    static func sample(isDemo: Bool = false, delay: Duration = .seconds(1), onSave: @escaping Saver = { _, _, _ in }) -> ShareModel {
        let poster = PreviewData.harbourPoster
        return ShareModel(
            isDemo: isDemo,
            load: { .image(jpeg: try ImagePreparer.prepare(poster)) },
            makeExtractor: { FixedEventExtractor(event: PreviewData.extracted, delay: delay) },
            save: onSave
        )
    }
}

#Preview("Share, sample poster") {
    ShareRootView(model: .sample(), onFinish: {}, onCancel: {})
}

#Preview("Share, demo, dark, large text") {
    ShareRootView(model: .sample(isDemo: true), onFinish: {}, onCancel: {})
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility2)
}

#Preview("Share, reading") {
    ShareRootView(model: .sample(delay: .seconds(3600)), onFinish: {}, onCancel: {})
}
#endif
