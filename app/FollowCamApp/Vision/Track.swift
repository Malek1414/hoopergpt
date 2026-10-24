import CoreGraphics
import Foundation

/// One object followed across frames by `TrackBook`. Box in Vision space (normalized, origin
/// bottom-left, y up), the same space as `Detection.box`.
struct Track: Equatable, Identifiable {
    let id: Int
    var cls: HooperClass
    var box: CGRect
    /// Box-centre velocity in normalized units per second.
    var velocity: CGVector
    var confidence: Float
    /// Detections matched so far.
    var hits: Int
    /// Timestamp (seconds, frame presentation time) of the last matched detection.
    var lastSeen: TimeInterval

    var center: CGPoint { CGPoint(x: box.midX, y: box.midY) }
}
