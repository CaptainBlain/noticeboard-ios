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
                .toolbar(.hidden, for: .navigationBar)
                .overlay(alignment: .top) {
                    // Backs the status bar so cards scroll under paper, not under the clock.
                    Palette.paper
                        .frame(height: 0)
                        .ignoresSafeArea(edges: .top)
                }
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
            VStack(spacing: 0) {
                header
                EmptyBoardView { isCapturing = true }
            }
        } else {
            board
        }
    }

    private var header: some View {
        BoardHeader {
            isShowingSettings = true
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.top, Spacing.s)
        .padding(.bottom, Spacing.xs)
    }

    private var board: some View {
        TimelineView(.everyMinute) { timeline in
            let sections = BoardSections.split(events, now: timeline.date)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Spacing.m, pinnedViews: [.sectionHeaders]) {
                    header
                    if settings.showsDemoNotices {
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
            .accessibilityIdentifier("EventCard-\(event.title)")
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

    @ViewBuilder
    private var addButton: some View {
        if !events.isEmpty {
            ZStack(alignment: .bottom) {
                // Fades the cards out behind the button so it never sits on top of text.
                LinearGradient(colors: [Palette.paper.opacity(0), Palette.paper], startPoint: .top, endPoint: .bottom)
                    .frame(height: Size.bottomFade)
                    .allowsHitTesting(false)
                    .ignoresSafeArea(edges: .bottom)
                    .accessibilityHidden(true)
                addButtonLabel
            }
        }
    }

    private var addButtonLabel: some View {
        Group {
            Button {
                isCapturing = true
            } label: {
                Label("Add event", systemImage: "plus.viewfinder")
            }
            .buttonStyle(.floating)
            .padding(.bottom, Spacing.l)
            .accessibilityHint("Capture a poster, photo or message")
            .accessibilityIdentifier("AddEventButton")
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
