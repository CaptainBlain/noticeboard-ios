import NoticeboardKit
import SwiftUI

/// The primary action on the detail screen. Asks for write-only calendar access the first time,
/// and explains what to do if access was refused.
struct CalendarButton: View {
    @Bindable var event: SavedEvent

    @Environment(\.openURL) private var openURL
    @Environment(\.modelContext) private var modelContext
    @State private var isWorking = false
    @State private var isShowingDenied = false
    @State private var errorMessage: String?
    @State private var feedback = FeedbackTrigger()
    @State private var service = EventKitCalendarService()

    private var isAdded: Bool { event.calendarEventIdentifier != nil }

    var body: some View {
        Button {
            Task { await add() }
        } label: {
            HStack(spacing: Spacing.s) {
                if isWorking {
                    ProgressView().tint(Palette.onAccent)
                } else {
                    Image(systemName: isAdded ? "checkmark.circle.fill" : "calendar.badge.plus")
                        .contentTransition(.symbolEffect(.replace))
                }
                Text(isAdded ? "Added to Calendar" : "Add to Calendar")
            }
        }
        .buttonStyle(.primary)
        .disabled(isWorking)
        .accessibilityIdentifier("AddToCalendarButton")
        .sensoryFeedback(.success, trigger: feedback)
        .accessibilityHint(isAdded ? "Adds another copy to your calendar" : "Adds this event to your default calendar")
        .alert("Calendar access is off", isPresented: $isShowingDenied) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            Button("Not now", role: .cancel) {}
        } message: {
            Text("To add events, allow Noticeboard to add events in Settings. It never reads your existing calendar.")
        }
        .alert("Could not add the event", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func add() async {
        isWorking = true
        defer { isWorking = false }
        do {
            let identifier = try await service.add(event)
            event.calendarEventIdentifier = identifier
            try? modelContext.saveKeepingAppAwake()
            feedback.fire()
        } catch CalendarError.accessDenied {
            isShowingDenied = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
