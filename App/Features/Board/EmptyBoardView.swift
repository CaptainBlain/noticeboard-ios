import NoticeboardKit
import SwiftUI

/// The first thing a new user sees: a small composition of pinned notes and a clear call to action.
struct EmptyBoardView: View {
    let onAdd: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var artworkSize = Size.emptyArtwork

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xl) {
                artwork
                    .frame(width: artworkSize, height: artworkSize)
                    .padding(.top, Spacing.xxl)

                VStack(spacing: Spacing.s) {
                    Text("Your board is empty")
                        .font(.nbTitle)
                        .foregroundStyle(Palette.ink)
                    Text("Snap a poster, pick a screenshot or paste a message. Noticeboard reads the details and keeps them here.")
                        .font(.nbCallout)
                        .foregroundStyle(Palette.inkSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, Spacing.xl)

                Button(action: onAdd) {
                    Label("Add your first event", systemImage: "plus.viewfinder")
                }
                .buttonStyle(.primary)
                .padding(.horizontal, Spacing.xxl)
                .accessibilityIdentifier("AddFirstEventButton")
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var artwork: some View {
        PhaseAnimator([false, true]) { lifted in
            ZStack {
                note(category: .music, angle: -12, offset: CGSize(width: -54, height: 18))
                note(category: .food, angle: 9, offset: CGSize(width: 52, height: 26))
                note(category: .community, angle: -2, offset: CGSize(width: 0, height: lifted && !reduceMotion ? -14 : -4))
                    .overlay(alignment: .top) {
                        Image(systemName: "pin.fill")
                            .font(.title)
                            .foregroundStyle(Palette.accent)
                            .rotationEffect(.degrees(18))
                            .offset(y: lifted && !reduceMotion ? -30 : -22)
                    }
            }
        } animation: { _ in
            reduceMotion ? nil : .easeInOut(duration: 2.4)
        }
        .accessibilityHidden(true)
    }

    private func note(category: EventCategory, angle: Double, offset: CGSize) -> some View {
        CategoryArtwork(category: category)
            .frame(width: artworkSize * 0.5, height: artworkSize * 0.62)
            .clipShape(.rect(cornerRadius: Radius.m, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.m, style: .continuous)
                    .strokeBorder(.white.opacity(0.25), lineWidth: Size.hairline)
            }
            .shadow(color: Elevation.floatingShadow, radius: Elevation.cardRadius, y: Elevation.cardY)
            .rotationEffect(.degrees(angle))
            .offset(offset)
    }
}

#Preview("Empty board") {
    EmptyBoardView {}
        .paperBackground()
}

#Preview("Empty board, dark, large text") {
    EmptyBoardView {}
        .paperBackground()
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility2)
}
