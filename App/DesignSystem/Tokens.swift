import NoticeboardKit
import SwiftUI

/// Colour tokens. Every value lives in the asset catalog with a designed dark variant.
enum Palette {
    static let accent = Color("AccentColor")
    static let onAccent = Color("OnAccent")
    static let paper = Color("Paper")
    static let surface = Color("Surface")
    static let surfaceSunken = Color("SurfaceSunken")
    static let ink = Color("Ink")
    static let inkSecondary = Color("InkSecondary")
    static let inkTertiary = Color("InkTertiary")
    static let hairline = Color("Hairline")
    static let success = Color("Success")
    static let caution = Color("Caution")
    static let danger = Color("Danger")

    static func category(_ category: EventCategory) -> Color {
        switch category {
        case .music: Color("CategoryMusic")
        case .food: Color("CategoryFood")
        case .arts: Color("CategoryArts")
        case .community: Color("CategoryCommunity")
        case .family: Color("CategoryFamily")
        case .sport: Color("CategorySport")
        case .learning: Color("CategoryLearning")
        case .nightlife: Color("CategoryNightlife")
        case .business: Color("CategoryBusiness")
        case .other: Color("CategoryOther")
        }
    }
}

/// Spacing on a 4 point grid.
enum Spacing {
    static let xxs: CGFloat = 2
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
    static let xxxl: CGFloat = 48
    /// Side margin for screens.
    static let screen: CGFloat = 20
}

/// Corner radii. All shapes use the continuous corner style.
enum Radius {
    static let s: CGFloat = 8
    static let m: CGFloat = 14
    static let l: CGFloat = 22
    static let xl: CGFloat = 32
}

/// Fixed sizes that scale with Dynamic Type through `@ScaledMetric` at the point of use.
enum Size {
    static let dateTileWidth: CGFloat = 58
    static let thumbnailWidth: CGFloat = 72
    static let thumbnailHeight: CGFloat = 92
    static let optionIcon: CGFloat = 48
    static let detailHeader: CGFloat = 420
    static let bottomFade: CGFloat = 120
    /// Room above a poster in the detail header for the status bar and navigation buttons.
    static let detailPosterTopInset: CGFloat = 108
    static let maxPreviewWidth: CGFloat = 320
    static let posterAspect: CGFloat = 600.0 / 840.0
    static let mapHeight: CGFloat = 170
    static let previewPoster: CGFloat = 400
    static let hairline: CGFloat = 1
    static let scanLine: CGFloat = 3
    static let emptyArtwork: CGFloat = 220
    static let minTapTarget: CGFloat = 44
}

/// Elevation for cards. Kept soft so the warm paper colour does the work.
enum Elevation {
    static let cardShadow = Color.black.opacity(0.06)
    static let cardRadius: CGFloat = 12
    static let cardY: CGFloat = 4
    static let floatingShadow = Color.black.opacity(0.16)
    static let floatingRadius: CGFloat = 20
    static let floatingY: CGFloat = 8
}

/// Typography. Display styles use the system serif (New York) for an editorial, printed feel;
/// body text stays in SF for legibility. All styles are Dynamic Type text styles.
extension Font {
    static let nbDisplay = Font.system(.largeTitle, design: .serif, weight: .bold)
    static let nbTitle = Font.system(.title2, design: .serif, weight: .semibold)
    static let nbHeadline = Font.system(.headline, design: .serif, weight: .semibold)
    static let nbBody = Font.body
    static let nbCallout = Font.callout
    static let nbFootnote = Font.footnote
    /// Small uppercase labels, set wide.
    static let nbEyebrow = Font.caption.weight(.semibold)
    static let nbDateNumber = Font.system(.title, design: .serif, weight: .bold).monospacedDigit()
    static let nbDateMonth = Font.caption2.weight(.heavy)
}

extension View {
    /// The wide, tracked, uppercase style used for labels and section headers.
    func eyebrowStyle(color: Color = Palette.inkSecondary) -> some View {
        font(.nbEyebrow)
            .fontWidth(.expanded)
            .textCase(.uppercase)
            .tracking(0.6)
            .foregroundStyle(color)
    }
}

/// Animation tokens. Use `Motion.animation(_:reduceMotion:)` so Reduce Motion is respected everywhere.
enum Motion {
    static let snappy = Animation.spring(duration: 0.35, bounce: 0.2)
    static let gentle = Animation.spring(duration: 0.55, bounce: 0.15)
    static let stagger: Double = 0.06
    static let statusInterval: Duration = .milliseconds(1400)

    static func animation(_ animation: Animation, reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : animation
    }
}
