import SwiftUI

/// An editable field with an eyebrow label. When the source did not contain the value,
/// a gentle hint says so until the user fills it in.
struct FieldRow: View {
    let label: String
    let systemImage: String
    @Binding var text: String
    var prompt = ""
    var isMissing = false
    var missingHint = "Not found on the poster"
    var axis: Axis = .horizontal
    var keyboard: UIKeyboardType = .default
    var contentType: UITextContentType?
    var capitalization: TextInputAutocapitalization = .sentences

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var showsHint: Bool {
        isMissing && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Label(label, systemImage: systemImage)
                .labelStyle(EyebrowLabelStyle())

            TextField(label, text: $text, prompt: Text(prompt).foregroundStyle(Palette.inkTertiary), axis: axis)
                .font(.nbBody)
                .foregroundStyle(Palette.ink)
                .keyboardType(keyboard)
                .textContentType(contentType)
                .textInputAutocapitalization(capitalization)
                .lineLimit(axis == .vertical ? 2...6 : 1...1)
                .padding(.vertical, Spacing.xs)
                .accessibilityHint(showsHint ? missingHint : "")

            if showsHint {
                Label(missingHint, systemImage: "questionmark.circle")
                    .font(.caption)
                    .foregroundStyle(Palette.caution)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                    .accessibilityHidden(true)
            }
        }
        .animation(Motion.animation(Motion.snappy, reduceMotion: reduceMotion), value: showsHint)
    }
}

/// Eyebrow label with a small leading icon, used above fields.
struct EyebrowLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Spacing.xs) {
            configuration.icon
                .imageScale(.small)
                .foregroundStyle(Palette.accent)
                .accessibilityHidden(true)
            configuration.title
        }
        .eyebrowStyle()
    }
}

/// A thin rule between rows inside a card.
struct CardDivider: View {
    var body: some View {
        Rectangle()
            .fill(Palette.hairline)
            .frame(height: Size.hairline)
            .accessibilityHidden(true)
    }
}

/// A tinted message card for notes, warnings and the demo mode notice.
struct NoticeCard: View {
    let title: String
    let message: String
    var systemImage = "info.circle.fill"
    var tint: Color = Palette.caution
    var bullets: [String] = []

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.m) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                if !message.isEmpty {
                    Text(message)
                        .font(.nbFootnote)
                        .foregroundStyle(Palette.inkSecondary)
                }
                ForEach(bullets, id: \.self) { bullet in
                    HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
                        Circle().fill(tint).frame(width: Spacing.xs + Spacing.xxs, height: Spacing.xs + Spacing.xxs)
                            .accessibilityHidden(true)
                        Text(bullet)
                            .font(.nbFootnote)
                            .foregroundStyle(Palette.inkSecondary)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(Spacing.l)
        .background(tint.opacity(0.1), in: .rect(cornerRadius: Radius.l, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.l, style: .continuous)
                .strokeBorder(tint.opacity(0.25), lineWidth: Size.hairline)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct FieldRowPreview: View {
    @State private var filled = "The Net Loft"
    @State private var empty = ""

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            FieldRow(label: "Venue", systemImage: "building.2", text: $filled)
            CardDivider()
            FieldRow(label: "Price", systemImage: "sterlingsign", text: $empty, prompt: "Add a price", isMissing: true)
        }
        .card()
        .padding(Spacing.screen)
    }
}

#Preview("Fields") {
    VStack(spacing: Spacing.l) {
        FieldRowPreview()
        NoticeCard(title: "Worth checking", message: "The year was not on the poster, so we assumed the next 14 March.", bullets: ["The end time is hard to read."])
            .padding(.horizontal, Spacing.screen)
    }
    .frame(maxHeight: .infinity)
    .paperBackground()
}

#Preview("Fields, dark, large text") {
    ScrollView {
        FieldRowPreview()
        NoticeCard(title: "Demo mode", message: "This is sample data.", systemImage: "wand.and.stars")
            .padding(.horizontal, Spacing.screen)
    }
    .paperBackground()
    .preferredColorScheme(.dark)
    .dynamicTypeSize(.accessibility2)
}
