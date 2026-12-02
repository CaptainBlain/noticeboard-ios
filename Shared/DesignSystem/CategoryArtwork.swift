import NoticeboardKit
import SwiftUI

/// Generated artwork for events without a poster: a category gradient with an oversized symbol
/// cropped off the corner, and a small one centred, like a printed ticket stub.
struct CategoryArtwork: View {
    let category: EventCategory
    var showsCentreSymbol = true

    var body: some View {
        let tint = Palette.category(category)
        GeometryReader { proxy in
            let side = max(proxy.size.width, proxy.size.height)
            ZStack {
                LinearGradient(
                    colors: [tint, tint.mix(with: .black, by: 0.35)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Image(systemName: category.symbolName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: side * 0.9, height: side * 0.9)
                    .foregroundStyle(.white.opacity(0.12))
                    .rotationEffect(.degrees(-14))
                    .offset(x: proxy.size.width * 0.32, y: proxy.size.height * 0.22)
                if showsCentreSymbol {
                    Image(systemName: category.symbolName)
                        .resizable()
                        .scaledToFit()
                        .frame(width: side * 0.26, height: side * 0.26)
                        .foregroundStyle(.white.opacity(0.92))
                        .symbolRenderingMode(.hierarchical)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

private extension Color {
    /// `Color.mix` is iOS 18 only; this is a small iOS 17 friendly stand in.
    func mix(with other: Color, by fraction: Double) -> Color {
        let base = UIColor(self)
        let blend = UIColor(other)
        return Color(UIColor { traits in
            let a = base.resolvedColor(with: traits)
            let b = blend.resolvedColor(with: traits)
            var (r1, g1, b1, a1): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
            var (r2, g2, b2, a2): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
            a.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
            b.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
            let t = CGFloat(fraction)
            return UIColor(red: r1 + (r2 - r1) * t, green: g1 + (g2 - g1) * t, blue: b1 + (b2 - b1) * t, alpha: a1 + (a2 - a1) * t)
        })
    }
}

#Preview("Artwork") {
    LazyVGrid(columns: [GridItem(.adaptive(minimum: 90))], spacing: Spacing.m) {
        ForEach(EventCategory.allCases) { category in
            CategoryArtwork(category: category)
                .frame(height: 110)
                .clipShape(.rect(cornerRadius: Radius.m, style: .continuous))
        }
    }
    .padding(Spacing.screen)
    .paperBackground()
}

#Preview("Artwork, dark") {
    CategoryArtwork(category: .nightlife)
        .frame(height: Size.detailHeader)
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
}
