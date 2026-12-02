import NoticeboardKit
import SwiftUI

/// API key entry, the current mode, privacy and about.
struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var keyInput = ""
    @State private var errorMessage: String?
    @State private var feedback = FeedbackTrigger()
    @FocusState private var isKeyFocused: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.l) {
                    statusCard
                    if settings.storeProblem == .couldNotMove {
                        NoticeCard(
                            title: "Sharing to Noticeboard is not ready",
                            message: "Your board could not be moved where the share sheet can reach it, so it is staying where it was. Free some storage, then close and reopen Noticeboard to try again.",
                            systemImage: "exclamationmark.triangle.fill"
                        )
                    }
                    keyCard
                    privacyCard
                    aboutCard
                }
                .padding(Spacing.screen)
                .animation(Motion.animation(Motion.gentle, reduceMotion: reduceMotion), value: settings.isDemoMode)
            }
            .scrollDismissesKeyboard(.interactively)
            .paperBackground()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(Palette.accent)
        .sensoryFeedback(.success, trigger: feedback)
    }

    private var statusCard: some View {
        HStack(spacing: Spacing.l) {
            Image(systemName: settings.isDemoMode ? "wand.and.stars" : "checkmark.seal.fill")
                .font(.title)
                .foregroundStyle(settings.isDemoMode ? Palette.caution : Palette.success)
                .contentTransition(.symbolEffect(.replace))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(settings.isDemoMode ? "Demo mode" : "Using your Claude API key")
                    .font(.nbHeadline)
                    .foregroundStyle(Palette.ink)
                Text(settings.isDemoMode
                     ? "Captures return sample events so you can try the app."
                     : "Captures are read by \(settings.configuration.model).")
                    .font(.nbFootnote)
                    .foregroundStyle(Palette.inkSecondary)
            }
            Spacer(minLength: 0)
        }
        .card()
        .accessibilityElement(children: .combine)
    }

    private var keyCard: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Label("Claude API key", systemImage: "key.fill")
                .labelStyle(EyebrowLabelStyle())

            if let masked = settings.maskedKey {
                HStack {
                    Text(masked)
                        .font(.system(.body, design: .monospaced))
                        .foregroundStyle(Palette.ink)
                        .accessibilityLabel("Key saved, ending \(masked.suffix(4))")
                    Spacer()
                    Pill(title: "In Keychain", systemImage: "lock.fill", tint: Palette.success)
                }
                Button("Remove key", systemImage: "trash", role: .destructive) {
                    do {
                        try settings.removeKey()
                    } catch {
                        errorMessage = "The key could not be removed."
                    }
                }
                .buttonStyle(.secondary)
            } else {
                SecureField("Key", text: $keyInput, prompt: Text("sk-ant-...").foregroundStyle(Palette.inkTertiary))
                    .font(.system(.body, design: .monospaced))
                    .textContentType(.password)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($isKeyFocused)
                    .padding(Spacing.m)
                    .background(Palette.surfaceSunken, in: .rect(cornerRadius: Radius.s, style: .continuous))
                    .submitLabel(.done)
                    .onSubmit(save)
                    .accessibilityLabel("Claude API key")

                if let hint = formatHint {
                    Label(hint, systemImage: "exclamationmark.circle")
                        .font(.caption)
                        .foregroundStyle(Palette.caution)
                }

                Button("Save key", systemImage: "checkmark", action: save)
                    .buttonStyle(.primary)
                    .disabled(keyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.nbFootnote)
                    .foregroundStyle(Palette.danger)
            }

            Text("Create a key in the Anthropic Console. It is stored in the Keychain on this device only, and is never synced or written anywhere else.")
                .font(.nbFootnote)
                .foregroundStyle(Palette.inkSecondary)
        }
        .card()
    }

    private var privacyCard: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Label("Privacy", systemImage: "hand.raised.fill")
                .labelStyle(EyebrowLabelStyle())
            Text("Photos and text you capture are sent only to the Claude API, using your own key, and only when you ask Noticeboard to read them. Images are resized and compressed first. In demo mode nothing leaves your phone. Links are opened directly from your phone.")
                .font(.nbCallout)
                .foregroundStyle(Palette.inkSecondary)
        }
        .card()
    }

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Label("About", systemImage: "info.circle.fill")
                .labelStyle(EyebrowLabelStyle())
            LabeledContent("Version", value: appVersion)
            CardDivider()
            LabeledContent("Model", value: settings.configuration.model)
            CardDivider()
            Text("Made by Brass Lantern Studios.")
                .font(.nbFootnote)
                .foregroundStyle(Palette.inkSecondary)
        }
        .font(.nbBody)
        .foregroundStyle(Palette.ink)
        .card()
    }

    private var formatHint: String? {
        let trimmed = keyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.hasPrefix("sk-ant-") else { return nil }
        return "Claude API keys usually start with sk-ant-."
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    private func save() {
        do {
            try settings.saveKey(keyInput)
            keyInput = ""
            errorMessage = nil
            isKeyFocused = false
            feedback.fire()
        } catch {
            errorMessage = "The key could not be saved."
        }
    }
}

#Preview("Settings, demo mode") {
    SettingsView()
        .environment(AppSettings.preview)
}

#Preview("Settings, key saved, dark") {
    SettingsView()
        .environment(AppSettings.previewWithKey)
        .preferredColorScheme(.dark)
}

#Preview("Settings, accessibility text") {
    SettingsView()
        .environment(AppSettings.preview)
        .dynamicTypeSize(.accessibility3)
}
