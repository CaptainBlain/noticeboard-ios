import SwiftUI

/// The one strong call to action on a screen. Full width, accent filled, springs on press.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(isEnabled ? Palette.onAccent : Palette.inkTertiary)
            .frame(maxWidth: .infinity, minHeight: Size.minTapTarget)
            .padding(.vertical, Spacing.s)
            .padding(.horizontal, Spacing.l)
            .background(isEnabled ? Palette.accent : Palette.surfaceSunken, in: .rect(cornerRadius: Radius.m, style: .continuous))
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(Motion.animation(Motion.snappy, reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

/// A quieter companion to the primary button: tinted fill, accent text.
struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Palette.accent)
            .frame(maxWidth: .infinity, minHeight: Size.minTapTarget)
            .padding(.vertical, Spacing.s)
            .padding(.horizontal, Spacing.l)
            .background(Palette.accent.opacity(0.12), in: .rect(cornerRadius: Radius.m, style: .continuous))
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(Motion.animation(Motion.snappy, reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

/// A floating capsule used for the board's add button.
struct FloatingButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Palette.onAccent)
            .padding(.vertical, Spacing.m)
            .padding(.horizontal, Spacing.xl)
            .frame(minHeight: Size.minTapTarget)
            .background(Palette.accent, in: .capsule)
            .shadow(color: Elevation.floatingShadow, radius: Elevation.floatingRadius, y: Elevation.floatingY)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.95 : 1)
            .animation(Motion.animation(Motion.snappy, reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

extension ButtonStyle where Self == SecondaryButtonStyle {
    static var secondary: SecondaryButtonStyle { SecondaryButtonStyle() }
}

extension ButtonStyle where Self == FloatingButtonStyle {
    static var floating: FloatingButtonStyle { FloatingButtonStyle() }
}

#Preview("Buttons") {
    VStack(spacing: Spacing.l) {
        Button("Add to Calendar", systemImage: "calendar.badge.plus") {}
            .buttonStyle(.primary)
        Button("Share", systemImage: "square.and.arrow.up") {}
            .buttonStyle(.secondary)
        Button("Save", systemImage: "checkmark") {}
            .buttonStyle(.primary)
            .disabled(true)
        Button("Add event", systemImage: "plus") {}
            .buttonStyle(.floating)
    }
    .padding(Spacing.screen)
    .paperBackground()
}

#Preview("Buttons, dark, large text") {
    VStack(spacing: Spacing.l) {
        Button("Add to Calendar", systemImage: "calendar.badge.plus") {}
            .buttonStyle(.primary)
        Button("Share", systemImage: "square.and.arrow.up") {}
            .buttonStyle(.secondary)
        Button("Add event", systemImage: "plus") {}
            .buttonStyle(.floating)
    }
    .padding(Spacing.screen)
    .paperBackground()
    .preferredColorScheme(.dark)
    .dynamicTypeSize(.accessibility2)
}
