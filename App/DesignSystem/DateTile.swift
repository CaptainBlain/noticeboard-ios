import SwiftUI
import NoticeboardKit

/// A calendar leaf: short month in the accent colour above a large serif day number.
struct DateTile: View {
    let date: Date
    var isPast = false

    @ScaledMetric(relativeTo: .title) private var width = Size.dateTileWidth
    private let formatting = EventFormatting()

    var body: some View {
        VStack(spacing: Spacing.xxs) {
            Text(formatting.monthAbbreviation(date))
                .font(.nbDateMonth)
                .fontWidth(.expanded)
                .textCase(.uppercase)
                .foregroundStyle(isPast ? Palette.inkSecondary : Palette.accent)
            Text(formatting.dayNumber(date))
                .font(.nbDateNumber)
                .foregroundStyle(Palette.ink)
        }
        .padding(.vertical, Spacing.s)
        .frame(minWidth: width)
        .background(Palette.surfaceSunken, in: .rect(cornerRadius: Radius.m, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(date.formatted(date: .complete, time: .omitted))
    }
}

#Preview("Date tiles") {
    HStack(spacing: Spacing.m) {
        DateTile(date: .now)
        DateTile(date: .now.addingTimeInterval(86_400 * 40))
        DateTile(date: .now.addingTimeInterval(-86_400 * 10), isPast: true)
    }
    .padding(Spacing.screen)
    .paperBackground()
}

#Preview("Date tiles, dark, large text") {
    HStack(spacing: Spacing.m) {
        DateTile(date: .now)
        DateTile(date: .now.addingTimeInterval(-86_400 * 10), isPast: true)
    }
    .padding(Spacing.screen)
    .paperBackground()
    .preferredColorScheme(.dark)
    .dynamicTypeSize(.accessibility3)
}
