import UIKit

/// Gives navigation titles the same serif display face as the rest of the app, on the paper colour.
/// SwiftUI reads these appearance objects, so both large and inline titles pick up the serif.
enum NavigationBarStyle {
    @MainActor
    static func apply() {
        let ink = UIColor(named: "Ink") ?? .label
        let paper = UIColor(named: "Paper") ?? .systemBackground

        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = paper
        appearance.shadowColor = .clear
        if let large = serifFont(style: .largeTitle, weight: .bold) {
            appearance.largeTitleTextAttributes = [.font: large, .foregroundColor: ink]
        }
        if let inline = serifFont(style: .headline, weight: .semibold) {
            appearance.titleTextAttributes = [.font: inline, .foregroundColor: ink]
        }

        let bar = UINavigationBar.appearance()
        bar.standardAppearance = appearance
        bar.compactAppearance = appearance
        bar.scrollEdgeAppearance = appearance
        bar.compactScrollEdgeAppearance = appearance
    }

    private static func serifFont(style: UIFont.TextStyle, weight: UIFont.Weight) -> UIFont? {
        let base = UIFont.preferredFont(forTextStyle: style)
        let weighted = UIFont.systemFont(ofSize: base.pointSize, weight: weight)
        guard let descriptor = weighted.fontDescriptor.withDesign(.serif) else { return nil }
        return UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(descriptor: descriptor, size: base.pointSize))
    }
}
