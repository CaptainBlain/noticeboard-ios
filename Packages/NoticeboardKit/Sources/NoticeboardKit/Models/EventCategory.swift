import Foundation

/// The broad kind of event. Raw values are the strings the extraction schema allows.
public enum EventCategory: String, CaseIterable, Codable, Sendable, Identifiable {
    case music
    case food
    case arts
    case community
    case family
    case sport
    case learning
    case nightlife
    case business
    case other

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .music: "Music"
        case .food: "Food and drink"
        case .arts: "Arts"
        case .community: "Community"
        case .family: "Family"
        case .sport: "Sport"
        case .learning: "Learning"
        case .nightlife: "Nightlife"
        case .business: "Business"
        case .other: "Other"
        }
    }

    /// SF Symbol used for pills and generated artwork.
    public var symbolName: String {
        switch self {
        case .music: "music.note"
        case .food: "fork.knife"
        case .arts: "paintpalette.fill"
        case .community: "person.3.fill"
        case .family: "figure.and.child.holdinghands"
        case .sport: "figure.run"
        case .learning: "book.fill"
        case .nightlife: "moon.stars.fill"
        case .business: "briefcase.fill"
        case .other: "sparkles"
        }
    }
}
