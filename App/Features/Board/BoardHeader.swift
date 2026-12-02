import SwiftUI

/// The board's masthead: today's date above the serif wordmark, with Settings on the right.
struct BoardHeader: View {
    let onSettings: () -> Void

    @ScaledMetric(relativeTo: .body) private var buttonSize = Size.minTapTarget

    var body: some View {
        HStack(alignment: .center, spacing: Spacing.m) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    .eyebrowStyle(color: Palette.accent)
                Text("Noticeboard")
                    .font(.nbDisplay)
                    .foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 0)
            Button(action: onSettings) {
                Image(systemName: "gearshape")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                    .frame(width: buttonSize, height: buttonSize)
                    .background(Palette.surface, in: .circle)
                    .overlay { Circle().strokeBorder(Palette.hairline, lineWidth: Size.hairline) }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
            .accessibilityIdentifier("SettingsButton")
        }
    }
}

#Preview("Board header") {
    BoardHeader {}
    .padding(Spacing.screen)
    .paperBackground()
}

#Preview("Board header, dark, large text") {
    BoardHeader {}
        .padding(Spacing.screen)
        .paperBackground()
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility2)
}
