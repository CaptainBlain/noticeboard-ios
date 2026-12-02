import SwiftUI

/// A counter that drives `.sensoryFeedback`. Incrementing it plays the feedback once.
struct FeedbackTrigger: Equatable {
    private(set) var count = 0
    mutating func fire() { count += 1 }
}
