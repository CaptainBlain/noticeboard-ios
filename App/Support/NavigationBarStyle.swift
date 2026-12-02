import UIKit

/// Gives navigation titles the same serif display face as the rest of the app.
enum NavigationBarStyle {
    @MainActor
    static func apply() {
        let appearance = UINavigationBar.appearance()
        if let large = serifFont(style: .largeTitle, weight: .bold) {
            appearance.largeTitleTextAttributes = [.font: large, .foregroundColor: UIColor(named: "Ink") ?? .label]
        }
        if let inline = serifFont(style: .headline, weight: .semibold) {
            appearance.titleTextAttributes = [.font: inline, .foregroundColor: UIColor(named: "Ink") ?? .label]
        }
    }

    private static func serifFont(style: UIFont.TextStyle, weight: UIFont.Weight) -> UIFont? {
        let base = UIFont.preferredFont(forTextStyle: style)
        let weighted = UIFont.systemFont(ofSize: base.pointSize, weight: weight)
        guard let descriptor = weighted.fontDescriptor.withDesign(.serif) else { return nil }
        return UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(descriptor: descriptor, size: base.pointSize))
    }
}
