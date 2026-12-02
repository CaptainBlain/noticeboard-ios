import NoticeboardKit
import SwiftData
import SwiftUI

/// The home screen: saved events as cards, split into Upcoming and Past with sticky headers.
struct BoardView: View {
    @Environment(AppSettings.self) private var settings
    @Query(sort: \SavedEvent.startDate) private var events: [SavedEvent]

    @State private var isCapturing = false
    @State private var isShowingSettings = false
    @Namespace private var zoom

    var body: some View {
        NavigationStack {
            content
                .paperBackground()
                .navigationTitle("Noticeboard")
                .toolbarBackground(Palette.paper, for: .navigationBar)
                .toolbar { toolbar }
                .navigationDestination(for: SavedEvent.self) { event in
                    EventDetailView(event: event)
                        .zoomDestination(id: event.id, in: zoom)
                }
                .overlay(alignment: .bottom) { addButton }
                .sheet(isPresented: $isCapturing) {
                    CaptureSheet()
                }
                .sheet(isPresented: $isShowingSettings) {
                    SettingsView()
                }
        }
        .tint(Palette.accent)
    }

    @ViewBuilder
    private var content: some View {
        if events.isEmpty {
            EmptyBoardView { isCapturing = true }
        } else {
            board
        }
    }

    private var board: some View {
        TimelineView(.everyMinute) { timeline in
            let sections = BoardSections.split(events, now: timeline.date)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Spacing.m, pinnedViews: [.sectionHeaders]) {
                    if settings.isDemoMode {
                        demoBanner
                    }
                    if !sections.upcoming.isEmpty {
                        Section {
                            cards(sections.upcoming, isPast: false)
                        } header: {
                            SectionHeader(title: "Upcoming", count: sections.upcoming.count)
                        }
                    }
                    if !sections.past.isEmpty {
                        Section {
                            cards(sections.past, isPast: true)
                        } header: {
                            SectionHeader(title: "Past", count: sections.past.count)
                        }
                    }
                }
                .padding(.bottom, Spacing.xxxl + Spacing.xxl)
            }
        }
    }

    private func cards(_ items: [SavedEvent], isPast: Bool) -> some View {
        ForEach(items) { event in
            NavigationLink(value: event) {
                EventCard(event: event, isPast: isPast)
                    .zoomSource(id: event.id, in: zoom)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, Spacing.screen)
        }
    }

    private var demoBanner: some View {
        Button {
            isShowingSettings = true
        } label: {
            NoticeCard(
                title: "Demo mode",
                message: "Results are sample data. Add your Claude API key in Settings to read real posters.",
                systemImage: "wand.and.stars"
            )
        }
        .buttonStyle(.plain)
        .padding(.horizontal, Spacing.screen)
        .padding(.top, Spacing.s)
        .accessibilityHint("Opens Settings")
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button("Settings", systemImage: "gearshape") {
                isShowingSettings = true
            }
        }
    }

    @ViewBuilder
    private var addButton: some View {
        if !events.isEmpty {
            Button {
                isCapturing = true
            } label: {
                Label("Add event", systemImage: "plus.viewfinder")
            }
            .buttonStyle(.floating)
            .padding(.bottom, Spacing.l)
            .accessibilityHint("Capture a poster, photo or message")
        }
    }
}

#Preview("Board") {
    BoardView()
        .environment(AppSettings.preview)
        .modelContainer(PreviewData.container)
}

#Preview("Board, dark") {
    BoardView()
        .environment(AppSettings.previewWithKey)
        .modelContainer(PreviewData.container)
        .preferredColorScheme(.dark)
}

#Preview("Board, accessibility text") {
    BoardView()
        .environment(AppSettings.previewWithKey)
        .modelContainer(PreviewData.container)
        .dynamicTypeSize(.accessibility3)
}

#Preview("Board, empty") {
    BoardView()
        .environment(AppSettings.preview)
        .modelContainer(PreviewData.emptyContainer)
}
