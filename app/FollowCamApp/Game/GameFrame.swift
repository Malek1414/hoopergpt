import CoreGraphics
import Foundation

/// What the game logic sees of one analysed frame.
struct GameFrame: Equatable {
    let t: TimeInterval
    /// Best ball box this frame (Vision space), nil if none.
    let ball: CGRect?
    /// Confirmed player tracks (cls == .player only).
    let players: [Track]
    let hoops: [CGRect]
}

enum Team: String, Codable, CaseIterable {
    case home, away
}
