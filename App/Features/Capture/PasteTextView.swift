import NoticeboardKit
import SwiftUI

/// Paste a message, some notes or a single link to an event page.
struct PasteTextView: View {
    let onSubmit: (String) -> Void

    @State private var text = ""
    @FocusState private var isFocused: Bool

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var detectedLink: URL? { LinkDetector.singleLink(in: text) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.l) {
                Text("Paste the details")
                    .font(.nbTitle)
                    .foregroundStyle(Palette.ink)

                VStack(alignment: .leading, spacing: Spacing.s) {
                    Label("Message or link", systemImage: "text.alignleft")
                        .labelStyle(EyebrowLabelStyle())
                    TextField(
                        "Message or link",
                        text: $text,
                        prompt: Text("Quiz night at the Crown, Friday 8pm...").foregroundStyle(Palette.inkTertiary),
                        axis: .vertical
                    )
                    .lineLimit(6...14)
                    .font(.nbBody)
                    .foregroundStyle(Palette.ink)
                    .focused($isFocused)
                }
                .card()

                HStack(spacing: Spacing.m) {
                    PasteButton(payloadType: String.self) { strings in
                        if let first = strings.first { text = first }
                    }
                    .buttonBorderShape(.capsule)
                    .tint(Palette.accent)
                    .labelStyle(.titleAndIcon)

                    if let detectedLink {
                        Pill(title: detectedLink.host() ?? "Link", systemImage: "link", tint: Palette.category(.learning))
                            .accessibilityLabel("Link detected: \(detectedLink.host() ?? "")")
                    }
                }

                if detectedLink != nil {
                    Text("Noticeboard opens the page from your phone and reads the event from its text.")
                        .font(.nbFootnote)
                        .foregroundStyle(Palette.inkSecondary)
                }
            }
            .padding(Spacing.screen)
        }
        .scrollDismissesKeyboard(.interactively)
        .paperBackground()
        .navigationTitle("Paste")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            Button {
                isFocused = false
                onSubmit(trimmed)
            } label: {
                Label("Read event", systemImage: "text.viewfinder")
            }
            .buttonStyle(.primary)
            .disabled(trimmed.isEmpty)
            .padding(.horizontal, Spacing.screen)
            .padding(.vertical, Spacing.m)
            .background(Palette.paper.opacity(0.96))
        }
        .onAppear { isFocused = true }
    }
}

#Preview("Paste") {
    NavigationStack {
        PasteTextView { _ in }
    }
}

#Preview("Paste, dark, large text") {
    NavigationStack {
        PasteTextView { _ in }
    }
    .preferredColorScheme(.dark)
    .dynamicTypeSize(.accessibility2)
}
