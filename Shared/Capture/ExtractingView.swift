import SwiftUI

/// The working state: the poster (or pasted text) with a scan line sweeping over it
/// and a status line that steps through what is happening.
struct ExtractingView: View {
    let image: Data?
    let text: String?
    let isPoster: Bool
    /// The share extension passes `nil`: its toolbar already has Cancel.
    var onCancel: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var statusIndex = 0
    @ScaledMetric(relativeTo: .body) private var posterHeight = Size.previewPoster

    private var statuses: [String] {
        [
            isPoster ? "Reading the poster" : "Reading the text",
            "Finding the date",
            "Looking for the venue",
            "Checking the details"
        ]
    }

    var body: some View {
        VStack(spacing: Spacing.xl) {
            preview
                .overlay { ScanOverlay(reduceMotion: reduceMotion) }
                .clipShape(.rect(cornerRadius: Radius.m, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: Radius.m, style: .continuous)
                        .strokeBorder(Palette.hairline, lineWidth: Size.hairline)
                }
                .shadow(color: Elevation.floatingShadow, radius: Elevation.floatingRadius, y: Elevation.floatingY)
                .frame(maxWidth: .infinity)
                .padding(.top, Spacing.l)
                .accessibilityHidden(true)

            VStack(spacing: Spacing.s) {
                ProgressView()
                    .tint(Palette.accent)
                Text(statuses[statusIndex])
                    .font(.nbHeadline)
                    .foregroundStyle(Palette.ink)
                    .contentTransition(.opacity)
                    .id(statusIndex)
                    .transition(reduceMotion ? .opacity : .push(from: .bottom))
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(statuses[statusIndex])
            .accessibilityAddTraits(.updatesFrequently)

            if let onCancel {
                Button("Cancel", role: .cancel, action: onCancel)
                    .buttonStyle(.secondary)
                    .padding(.horizontal, Spacing.xxl)
            }
        }
        .padding(Spacing.screen)
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: Motion.statusInterval)
                guard !Task.isCancelled else { return }
                withAnimation(Motion.animation(Motion.gentle, reduceMotion: reduceMotion) ?? .linear(duration: 0.2)) {
                    statusIndex = min(statusIndex + 1, statuses.count - 1)
                }
            }
        }
    }

    @ViewBuilder
    private var preview: some View {
        if let image, let uiImage = UIImage(data: image) {
            // The whole poster at its own proportions, so nothing is cropped while it is read.
            let ratio = uiImage.size.width / max(uiImage.size.height, 1)
            let height = min(posterHeight, Size.maxPreviewWidth / max(ratio, 0.01))
            Image(uiImage: uiImage)
                .resizable()
                .frame(width: height * ratio, height: height)
        } else {
            Text(text ?? "")
                .font(.system(.callout, design: .monospaced))
                .foregroundStyle(Palette.inkSecondary)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .frame(height: posterHeight * 0.6, alignment: .topLeading)
                .padding(Spacing.l)
                .background(Palette.surface)
        }
    }
}

/// A soft shimmer plus a bright scan line moving top to bottom. A gentle static tint under Reduce Motion.
private struct ScanOverlay: View {
    let reduceMotion: Bool

    var body: some View {
        if reduceMotion {
            Palette.accent.opacity(0.08)
        } else if LaunchOptions.freezeExtraction {
            // Screenshot runs hold the scan part way down the poster.
            GeometryReader { proxy in
                scan(at: proxy.size.height * 0.58)
            }
            .allowsHitTesting(false)
        } else {
            GeometryReader { proxy in
                KeyframeAnimator(initialValue: 0.0, repeating: true) { progress in
                    scan(at: proxy.size.height * progress)
                } keyframes: { _ in
                    CubicKeyframe(1.0, duration: 1.6)
                    CubicKeyframe(0.0, duration: 1.6)
                }
            }
            .allowsHitTesting(false)
        }
    }

    private func scan(at y: CGFloat) -> some View {
        ZStack(alignment: .top) {
            LinearGradient(
                colors: [Palette.accent.opacity(0), Palette.accent.opacity(0.32)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: max(0, y))
            .frame(maxHeight: .infinity, alignment: .top)

            Rectangle()
                .fill(Palette.accent)
                .frame(height: Size.scanLine)
                .shadow(color: Palette.accent, radius: Spacing.s)
                .offset(y: y)
        }
    }
}

#Preview("Extracting a poster") {
    ExtractingView(image: PreviewData.posterJPEG, text: nil, isPoster: true) {}
        .paperBackground()
}

#Preview("Extracting text, dark") {
    ExtractingView(image: nil, text: "Quiz night at the Crown, Friday 8pm, teams of up to six, £2 a head.", isPoster: false) {}
        .paperBackground()
        .preferredColorScheme(.dark)
}
