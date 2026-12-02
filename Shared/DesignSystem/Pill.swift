import NoticeboardKit
import SwiftUI

/// A compact capsule label. Used for categories and small statuses.
struct Pill: View {
    let title: String
    var systemImage: String?
    var tint: Color = Palette.accent
    var isSelected = false

    var body: some View {
        HStack(spacing: Spacing.xs) {
            if let systemImage {
                Image(systemName: systemImage)
                    .imageScale(.small)
                    .accessibilityHidden(true)
            }
            Text(title)
                .lineLimit(1)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(isSelected ? Palette.onAccent : tint)
        .padding(.horizontal, Spacing.m)
        .padding(.vertical, Spacing.xs + Spacing.xxs)
        .background(isSelected ? tint : tint.opacity(0.14), in: .capsule)
    }
}

extension Pill {
    init(category: EventCategory, isSelected: Bool = false) {
        self.init(title: category.displayName, systemImage: category.symbolName, tint: Palette.category(category), isSelected: isSelected)
    }
}

#Preview("Pills") {
    VStack(alignment: .leading, spacing: Spacing.m) {
        ForEach(EventCategory.allCases) { category in
            HStack {
                Pill(category: category)
                Pill(category: category, isSelected: true)
            }
        }
        Pill(title: "Demo mode", systemImage: "wand.and.stars", tint: Palette.caution)
    }
    .padding(Spacing.screen)
    .paperBackground()
}

#Preview("Pills, dark") {
    VStack(alignment: .leading, spacing: Spacing.m) {
        ForEach(EventCategory.allCases) { category in
            HStack {
                Pill(category: category)
                Pill(category: category, isSelected: true)
            }
        }
    }
    .padding(Spacing.screen)
    .paperBackground()
    .preferredColorScheme(.dark)
}
