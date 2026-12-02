import NoticeboardKit
import SwiftData
import SwiftUI

/// The full event: a stretchy poster header, the facts, a map and the calendar action.
struct EventDetailView: View {
    @Bindable var event: SavedEvent

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var isEditing = false
    @State private var isConfirmingDelete = false
    @ScaledMetric(relativeTo: .largeTitle) private var headerHeight = Size.detailHeader

    private let formatting = EventFormatting()

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                StretchyHeader(height: headerHeight) {
                    header
                        .overlay(alignment: .top) {
                            // Keeps the status bar and back button legible over bright posters.
                            LinearGradient(colors: [.black.opacity(0.45), .clear], startPoint: .top, endPoint: .bottom)
                                .frame(height: headerHeight * 0.4)
                                .allowsHitTesting(false)
                        }
                }

                VStack(alignment: .leading, spacing: Spacing.xl) {
                    titleBlock
                    CalendarButton(event: event)
                    facts
                    if let summary = event.summary {
                        Text(summary)
                            .font(.nbBody)
                            .foregroundStyle(Palette.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if let query = event.locationQuery {
                        LocationSnippet(query: query, title: event.venue ?? event.title)
                    }
                    actions
                }
                .padding(Spacing.screen)
                .padding(.top, Spacing.s)
                .background(Palette.paper, in: UnevenRoundedRectangle(topLeadingRadius: Radius.xl, topTrailingRadius: Radius.xl, style: .continuous))
                .offset(y: -Radius.xl)
            }
        }
        .ignoresSafeArea(edges: .top)
        .paperBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Edit", systemImage: "pencil") { isEditing = true }
                    Button("Delete", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.body.weight(.semibold))
                        .frame(width: Size.minTapTarget * 0.8, height: Size.minTapTarget * 0.8)
                        .background(.ultraThinMaterial, in: .circle)
                }
                .accessibilityLabel("More")
            }
        }
        .confirmationDialog("Delete this event?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                modelContext.delete(event)
                try? modelContext.saveKeepingAppAwake()
                dismiss()
            }
        } message: {
            Text("It is removed from your board. Anything already added to your calendar stays there.")
        }
        .sheet(isPresented: $isEditing) {
            NavigationStack {
                ReviewView(
                    payload: ReviewPayload(draft: EventDraft(event: event), poster: event.posterImage, source: event.source, isDemo: false),
                    mode: .edit
                ) { draft in
                    draft.apply(to: event)
                    try? modelContext.saveKeepingAppAwake()
                    isEditing = false
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { isEditing = false }
                    }
                }
            }
            .tint(Palette.accent)
        }
    }

    /// A poster is shown whole, floating over a blurred copy of itself. Events without one
    /// get full bleed category artwork.
    @ViewBuilder
    private var header: some View {
        if let poster = event.posterImage {
            PosterArtwork(imageData: poster, category: event.category, cacheKey: event.id.uuidString, targetLength: headerHeight * 1.5, contentMode: .fit)
                .clipShape(.rect(cornerRadius: Radius.s, style: .continuous))
                .shadow(color: .black.opacity(0.35), radius: Elevation.floatingRadius, y: Elevation.floatingY)
                .padding(.top, Size.detailPosterTopInset)
                .padding(.bottom, Radius.xl + Spacing.l)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    // The backdrop never affects layout, so the poster always sits between the bars.
                    PosterArtwork(imageData: poster, category: event.category, cacheKey: event.id.uuidString, targetLength: headerHeight)
                        .blur(radius: Spacing.xxl)
                        .scaleEffect(1.3)
                        .overlay(Color.black.opacity(0.25))
                }
        } else {
            PosterArtwork(imageData: nil, category: event.category, targetLength: headerHeight)
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Pill(category: event.category)
            Text(event.title)
                .font(.nbDisplay)
                .foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)
            Text(formatting.schedule(start: event.startDate, end: event.endDate, isAllDay: event.isAllDay))
                .font(.nbHeadline)
                .foregroundStyle(Palette.accent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var facts: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            let rows = factRows
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                InfoRow(label: row.label, value: row.value, systemImage: row.symbol)
                if index < rows.count - 1 { CardDivider() }
            }
        }
        .card()
        .opacity(factRows.isEmpty ? 0 : 1)
    }

    private var factRows: [(label: String, value: String, symbol: String)] {
        var rows: [(String, String, String)] = []
        if let venue = event.venue { rows.append(("Venue", venue, "building.2")) }
        if let address = event.address { rows.append(("Address", address, "mappin.and.ellipse")) }
        if let price = event.price { rows.append(("Price", price, "tag")) }
        if let organiser = event.organiser { rows.append(("Organiser", organiser, "person.crop.circle")) }
        return rows
    }

    private var actions: some View {
        VStack(spacing: Spacing.m) {
            if let url = event.bookingURL {
                Link(destination: url) {
                    Label("Book or find out more", systemImage: "ticket")
                }
                .buttonStyle(.secondary)
            }
            ShareLink(item: formatting.shareText(for: event), subject: Text(event.title)) {
                Label("Share", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(.secondary)
        }
    }
}

/// A labelled fact with a leading symbol.
struct InfoRow: View {
    let label: String
    let value: String
    let systemImage: String

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Label(label, systemImage: systemImage)
                .labelStyle(EyebrowLabelStyle())
            Text(value)
                .font(.nbBody)
                .foregroundStyle(Palette.ink)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// A header that grows when the scroll view is pulled down, anchored to its bottom edge.
struct StretchyHeader<Content: View>: View {
    let height: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        let baseHeight = max(height, 1)
        content
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .clipped()
            .visualEffect { effect, proxy in
                let pull = max(0, proxy.frame(in: .scrollView).minY)
                return effect
                    .scaleEffect(1 + pull / baseHeight, anchor: .bottom)
            }
    }
}

#Preview("Detail") {
    NavigationStack {
        EventDetailView(event: PreviewData.events[0])
    }
    .modelContainer(PreviewData.container)
}

#Preview("Detail, no poster, dark") {
    NavigationStack {
        EventDetailView(event: PreviewData.events[1])
    }
    .modelContainer(PreviewData.container)
    .preferredColorScheme(.dark)
}

#Preview("Detail, accessibility text") {
    NavigationStack {
        EventDetailView(event: PreviewData.events[2])
    }
    .modelContainer(PreviewData.container)
    .dynamicTypeSize(.accessibility3)
}
