import SwiftUI

/// The standard card container: warm surface, continuous corners, hairline edge and a soft shadow.
struct CardBackground: ViewModifier {
    var radius: CGFloat = Radius.l
    var padding: CGFloat = Spacing.l

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Palette.surface, in: .rect(cornerRadius: radius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Palette.hairline, lineWidth: Size.hairline)
            }
            .shadow(color: Elevation.cardShadow, radius: Elevation.cardRadius, y: Elevation.cardY)
    }
}

extension View {
    func card(radius: CGFloat = Radius.l, padding: CGFloat = Spacing.l) -> some View {
        modifier(CardBackground(radius: radius, padding: padding))
    }

    /// Paper background for whole screens.
    func paperBackground() -> some View {
        background(Palette.paper.ignoresSafeArea())
    }
}

/// A sticky section header that sits on the paper colour.
struct SectionHeader: View {
    let title: String
    var count: Int?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
            Text(title).eyebrowStyle(color: Palette.ink)
            if let count {
                Text(count, format: .number)
                    .eyebrowStyle()
                    .accessibilityLabel("\(count) events")
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.vertical, Spacing.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.paper.opacity(0.96))
        .accessibilityAddTraits(.isHeader)
    }
}

#Preview("Card and header") {
    VStack(spacing: Spacing.l) {
        SectionHeader(title: "Upcoming", count: 3)
        Text("A card holds content on the paper background.")
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
            .padding(.horizontal, Spacing.screen)
    }
    .frame(maxHeight: .infinity)
    .paperBackground()
}

#Preview("Card and header, dark") {
    VStack(spacing: Spacing.l) {
        SectionHeader(title: "Past", count: 12)
        Text("A card holds content on the paper background.")
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
            .padding(.horizontal, Spacing.screen)
    }
    .frame(maxHeight: .infinity)
    .paperBackground()
    .preferredColorScheme(.dark)
}
