import MapKit
import SwiftUI

/// A small, quiet map of the venue. Hidden entirely if the place cannot be found.
struct LocationSnippet: View {
    let query: String
    let title: String

    @State private var item: MKMapItem?
    @State private var didSearch = false
    @ScaledMetric(relativeTo: .body) private var height = Size.mapHeight

    var body: some View {
        Group {
            if let item {
                VStack(alignment: .leading, spacing: Spacing.m) {
                    Label("Location", systemImage: "map")
                        .labelStyle(EyebrowLabelStyle())

                    Map(initialPosition: .region(MKCoordinateRegion(center: item.placemark.coordinate, latitudinalMeters: 900, longitudinalMeters: 900)), interactionModes: []) {
                        Marker(title, systemImage: "mappin", coordinate: item.placemark.coordinate)
                            .tint(Palette.accent)
                    }
                    .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
                    .frame(height: height)
                    .clipShape(.rect(cornerRadius: Radius.m, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: Radius.m, style: .continuous)
                            .strokeBorder(Palette.hairline, lineWidth: Size.hairline)
                    }
                    .accessibilityLabel("Map showing \(title)")

                    Button {
                        item.name = title
                        item.openInMaps()
                    } label: {
                        Label("Open in Maps", systemImage: "arrow.up.right.square")
                            .font(.subheadline.weight(.semibold))
                    }
                    .tint(Palette.accent)
                }
                .card()
                .transition(.opacity)
            }
        }
        .task(id: query) { await search() }
    }

    private func search() async {
        guard !didSearch else { return }
        didSearch = true
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.resultTypes = [.address, .pointOfInterest]
        let response = try? await MKLocalSearch(request: request).start()
        withAnimation { item = response?.mapItems.first }
    }
}

#Preview("Location") {
    ScrollView {
        LocationSnippet(query: "Quay Street, Whitby", title: "The Net Loft")
            .padding(Spacing.screen)
    }
    .paperBackground()
}

#Preview("Location, dark") {
    ScrollView {
        LocationSnippet(query: "Gas Street, Birmingham", title: "Canal Basin")
            .padding(Spacing.screen)
    }
    .paperBackground()
    .preferredColorScheme(.dark)
}
