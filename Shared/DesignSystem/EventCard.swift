import NoticeboardKit
import SwiftUI

/// The board's card: date tile, title, time, venue and category, with the poster on the right.
/// At accessibility text sizes it stacks vertically so nothing truncates.
struct EventCard: View {
    let event: SavedEvent
    var isPast = false

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var thumbnailWidth = Size.thumbnailWidth
    @ScaledMetric(relativeTo: .body) private var thumbnailHeight = Size.thumbnailHeight
    private let formatting = EventFormatting()

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.m))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.m))

        layout {
            DateTile(date: event.startDate, isPast: isPast)

            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(event.title)
                    .font(.nbHeadline)
                    .foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.leading)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)

                Label(timeLine, systemImage: "clock")
                    .labelStyle(CompactLabelStyle())

                if let venue = event.venue ?? event.address {
                    Label(venue, systemImage: "mappin.and.ellipse")
                        .labelStyle(CompactLabelStyle())
                }

                Pill(category: event.category)
                    .padding(.top, Spacing.xs)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if !dynamicTypeSize.isAccessibilitySize {
                PosterArtwork(
                    imageData: event.posterImage,
                    category: event.category,
                    cacheKey: event.id.uuidString,
                    targetLength: thumbnailHeight,
                    showsCentreSymbol: true
                )
                .frame(width: thumbnailWidth, height: thumbnailHeight)
                .clipShape(.rect(cornerRadius: Radius.m, style: .continuous))
            }
        }
        .card()
        .saturation(isPast ? 0.4 : 1)
        .opacity(isPast ? 0.85 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityHint("Opens the event details")
        .accessibilityAddTraits(.isButton)
    }

    private var timeLine: String {
        if event.isAllDay { return "All day" }
        let start = formatting.timeText(event.startDate)
        guard let end = event.endDate else { return start }
        return "\(start) to \(formatting.timeText(end))"
    }

    private var accessibilityText: String {
        var parts = [event.title, formatting.schedule(start: event.startDate, end: event.endDate, isAllDay: event.isAllDay)]
        if let venue = event.venue ?? event.address { parts.append(venue) }
        parts.append(event.category.displayName)
        if isPast { parts.append("Past event") }
        return parts.joined(separator: ", ")
    }
}

/// Small icon and text pair in the secondary ink colour.
struct CompactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            configuration.icon
                .foregroundStyle(Palette.inkTertiary)
                .imageScale(.small)
            configuration.title
                .foregroundStyle(Palette.inkSecondary)
                .lineLimit(2)
        }
        .font(.nbFootnote)
    }
}

#Preview("Event cards") {
    ScrollView {
        VStack(spacing: Spacing.m) {
            ForEach(PreviewData.events) { event in
                EventCard(event: event)
            }
            EventCard(event: PreviewData.pastEvent, isPast: true)
        }
        .padding(Spacing.screen)
    }
    .paperBackground()
    .modelContainer(PreviewData.container)
}

#Preview("Event cards, dark") {
    ScrollView {
        VStack(spacing: Spacing.m) {
            ForEach(PreviewData.events) { event in
                EventCard(event: event)
            }
        }
        .padding(Spacing.screen)
    }
    .paperBackground()
    .preferredColorScheme(.dark)
    .modelContainer(PreviewData.container)
}

#Preview("Event card, accessibility text") {
    ScrollView {
        EventCard(event: PreviewData.events[0])
            .padding(Spacing.screen)
    }
    .paperBackground()
    .dynamicTypeSize(.accessibility3)
    .modelContainer(PreviewData.container)
}
