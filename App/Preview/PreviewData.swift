import NoticeboardKit
import SwiftData
import SwiftUI
import UIKit

/// Sample content for previews. Nothing here ships in a release build path.
@MainActor
enum PreviewData {
    static let container: ModelContainer = {
        let container = try! ModelContainer(for: SavedEvent.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        for event in events + [pastEvent] {
            container.mainContext.insert(event)
        }
        return container
    }()

    static let emptyContainer: ModelContainer = {
        try! ModelContainer(for: SavedEvent.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }()

    static func day(_ offset: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: .now)
        let day = calendar.date(byAdding: .day, value: offset, to: start)!
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)!
    }

    static let events: [SavedEvent] = [
        SavedEvent(
            title: "Harbour Lights Folk Night",
            startDate: day(3, 19, 30),
            endDate: day(3, 23),
            venue: "The Net Loft",
            address: "Quay Street, Whitby",
            price: "12 pounds advance",
            organiser: "Whitby Folk Collective",
            bookingLink: "https://example.com/harbour-lights",
            summary: "An evening of traditional and new folk music with three local acts.",
            category: .music,
            source: .photo,
            posterImage: posterJPEG
        ),
        SavedEvent(
            title: "Riverside Night Market",
            startDate: day(5, 17, 30),
            endDate: day(5, 22),
            venue: "Canal Basin",
            address: "Gas Street, Birmingham",
            price: "Free entry",
            summary: "Street food and makers along the towpath, with acoustic sets from 7pm.",
            category: .food
        ),
        SavedEvent(
            title: "Saturday Park Clean Up",
            startDate: day(8, 10),
            venue: "Victoria Park bandstand",
            price: "Free",
            organiser: "Friends of Victoria Park",
            category: .community
        )
    ]

    static let pastEvent = SavedEvent(
        title: "Pottery Taster Evening",
        startDate: day(-12, 18, 30),
        venue: "The Kiln Room",
        category: .arts
    )

    static var extracted: ExtractedEvent {
        ExtractedEvent(
            title: "Harbour Lights Folk Night",
            start: day(3, 19, 30),
            end: nil,
            venue: "The Net Loft",
            address: nil,
            price: "12 pounds advance",
            organiser: nil,
            bookingURL: URL(string: "https://example.com/harbour-lights"),
            summary: "An evening of traditional and new folk music with three local acts.",
            category: .music,
            notes: ["The end time is hard to read on the poster."],
            yearWasInferred: true
        )
    }

    /// A simple generated poster so previews have an image to show.
    static let posterJPEG: Data = {
        let size = CGSize(width: 600, height: 840)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { context in
            let colors = [UIColor(red: 0.12, green: 0.15, blue: 0.3, alpha: 1).cgColor, UIColor(red: 0.76, green: 0.27, blue: 0.18, alpha: 1).cgColor]
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 1])!
            context.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
            let title = NSAttributedString(string: "HARBOUR\nLIGHTS\nFOLK NIGHT", attributes: [
                .font: UIFont.systemFont(ofSize: 84, weight: .black),
                .foregroundColor: UIColor(white: 1, alpha: 0.95)
            ])
            title.draw(in: CGRect(x: 40, y: 80, width: size.width - 80, height: 400))
            let detail = NSAttributedString(string: "Sat 16 Jan  19:30\nThe Net Loft, Whitby", attributes: [
                .font: UIFont.systemFont(ofSize: 34, weight: .semibold),
                .foregroundColor: UIColor(white: 1, alpha: 0.85)
            ])
            detail.draw(in: CGRect(x: 40, y: 600, width: size.width - 80, height: 200))
        }
        return image.jpegData(compressionQuality: 0.8) ?? Data()
    }()
}
