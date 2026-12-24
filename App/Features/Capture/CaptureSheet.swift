import NoticeboardKit
import PhotosUI
import SwiftData
import SwiftUI

/// The add flow: choose a source, watch it being read, then review and save.
struct CaptureSheet: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var model = CaptureModel()
    @State private var photoItem: PhotosPickerItem?
    @State private var isShowingCamera = false
    @State private var saveFeedback = FeedbackTrigger()
    @State private var didAutoCapture = false

    var body: some View {
        NavigationStack(path: $model.path) {
            ScrollView {
                Group {
                    if model.phase == .working {
                        ExtractingView(
                            image: model.previewImage,
                            text: model.previewText,
                            isPoster: model.source == .photo || model.source == .camera,
                            onCancel: model.cancel
                        )
                        .transition(.opacity)
                    } else {
                        chooser
                            .transition(.opacity)
                    }
                }
                .animation(Motion.animation(Motion.gentle, reduceMotion: reduceMotion), value: model.phase)
            }
            .paperBackground()
            .navigationTitle("Add an event")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        model.cancel()
                        dismiss()
                    }
                }
            }
            .navigationDestination(for: CaptureRoute.self) { route in
                switch route {
                case .paste:
                    PasteTextView { text in
                        model.startText(text, extractor: settings.makeExtractor(), isDemo: settings.showsDemoNotices)
                    }
                case .review(let payload):
                    ReviewView(payload: payload, mode: .create) { draft in
                        save(draft, payload: payload)
                    }
                }
            }
        }
        .tint(Palette.accent)
        .sensoryFeedback(.success, trigger: saveFeedback)
        .task { autoCaptureIfRequested() }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            photoItem = nil
            model.startImage({
                guard let data = try await item.loadTransferable(type: Data.self) else {
                    throw ImagePreparer.Failure.unreadableImage
                }
                return data
            }, source: .photo, extractor: settings.makeExtractor(), isDemo: settings.showsDemoNotices)
        }
        .fullScreenCover(isPresented: $isShowingCamera) {
            CameraPicker { image in
                let data = image.jpegData(compressionQuality: 0.9) ?? Data()
                model.startImage({ data }, source: .camera, extractor: settings.makeExtractor(), isDemo: settings.showsDemoNotices)
            }
            .ignoresSafeArea()
        }
    }

    private var chooser: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("What did you see?")
                    .font(.nbDisplay)
                    .foregroundStyle(Palette.ink)
                Text("Noticeboard reads the title, date, place and price for you to check.")
                    .font(.nbCallout)
                    .foregroundStyle(Palette.inkSecondary)
            }
            .padding(.bottom, Spacing.s)

            if case .failed(let message, let suggestion) = model.phase {
                VStack(spacing: Spacing.m) {
                    NoticeCard(title: message, message: suggestion ?? "", systemImage: "exclamationmark.triangle.fill", tint: Palette.danger)
                    Button("Try again", systemImage: "arrow.clockwise", action: model.tryAgain)
                        .buttonStyle(.secondary)
                }
            }

            photoOption
                .buttonStyle(.plain)
                .accessibilityIdentifier("PhotoOption")

            Button {
                isShowingCamera = true
            } label: {
                CaptureOption(
                    title: "Take a photo",
                    subtitle: CameraPicker.isAvailable ? "Point at a poster on the wall" : "The camera is not available on this device",
                    systemImage: "camera.viewfinder",
                    tint: Palette.category(.community)
                )
            }
            .buttonStyle(.plain)
            .disabled(!CameraPicker.isAvailable)
            .accessibilityIdentifier("CameraOption")

            NavigationLink(value: CaptureRoute.paste) {
                CaptureOption(
                    title: "Paste text or a link",
                    subtitle: "A message, an email or an event page",
                    systemImage: "doc.on.clipboard",
                    tint: Palette.category(.learning)
                )
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: Spacing.s) {
                Label("Posters read best straight on, filling most of the frame.", systemImage: "lightbulb")
                if settings.showsDemoNotices {
                    Label("Demo mode: results are sample events.", systemImage: "wand.and.stars")
                }
            }
            .font(.nbFootnote)
            .foregroundStyle(Palette.inkSecondary)
            .padding(.top, Spacing.s)
        }
        .padding(Spacing.screen)
    }

    @ViewBuilder
    private var photoOption: some View {
        let label = CaptureOption(
            title: "Choose a photo",
            subtitle: "A poster, flyer or screenshot from your library",
            systemImage: "photo.on.rectangle.angled",
            tint: Palette.category(.arts)
        )
        if LaunchOptions.chooseSamplePoster {
            Button(action: captureSamplePoster) { label }
        } else {
            PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) { label }
        }
    }

    /// Screenshot runs read the sample poster straight away, without the system photo picker.
    private func autoCaptureIfRequested() {
        guard LaunchOptions.autoCaptureSamplePoster, !didAutoCapture else { return }
        didAutoCapture = true
        captureSamplePoster()
    }

    private func captureSamplePoster() {
        let poster = PreviewData.harbourPoster
        model.startImage({ poster }, source: .photo, extractor: settings.makeExtractor(), isDemo: settings.showsDemoNotices)
    }

    private func save(_ draft: EventDraft, payload: ReviewPayload) {
        let event = draft.makeEvent(source: payload.source, posterImage: payload.poster)
        modelContext.insert(event)
        try? modelContext.saveKeepingAppAwake()
        saveFeedback.fire()
        dismiss()
    }
}

/// One of the three large source options.
struct CaptureOption: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let tint: Color

    @Environment(\.isEnabled) private var isEnabled
    @ScaledMetric(relativeTo: .title2) private var iconSize = Size.optionIcon

    var body: some View {
        HStack(spacing: Spacing.l) {
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(tint)
                .frame(width: iconSize, height: iconSize)
                .background(tint.opacity(0.14), in: .rect(cornerRadius: Radius.m, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(title)
                    .font(.nbHeadline)
                    .foregroundStyle(Palette.ink)
                Text(subtitle)
                    .font(.nbFootnote)
                    .foregroundStyle(Palette.inkSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Palette.inkTertiary)
                .accessibilityHidden(true)
        }
        .card()
        .opacity(isEnabled ? 1 : 0.55)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Capture sheet") {
    CaptureSheet()
        .environment(AppSettings.preview)
        .modelContainer(PreviewData.emptyContainer)
}

#Preview("Capture sheet, dark, large text") {
    CaptureSheet()
        .environment(AppSettings.previewWithKey)
        .modelContainer(PreviewData.emptyContainer)
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility2)
}
