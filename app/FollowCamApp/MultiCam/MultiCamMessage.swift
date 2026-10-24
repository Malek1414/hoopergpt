import CoreGraphics
import Foundation

/// What one phone saw at one moment, sent to the host 10 times a second while recording.
/// `ball` is in Vision space (normalized, origin bottom-left, y up); nil when no ball was seen.
struct Sighting: Codable, Equatable {
    let view: UUID
    let hostMs: Double
    let ball: CGRect?
    let ballConfidence: Float?
    let players: Int
}

/// Everything the phones of one multi-cam session say to each other over Multipeer.
enum MultiCamMessage: Codable, Equatable {
    case hello(name: String, device: String)
    case ping(t0: Double)
    case pong(t0: Double, t1: Double, t2: Double)
    case record(session: UUID, startHostMs: Double)
    case stop
    case sighting(Sighting)
    case thumbnail(view: UUID, jpeg: Data)

    /// Binary property list: JPEG thumbnails travel as raw bytes, not base64 as in JSON.
    func encoded() throws -> Data {
        let e = PropertyListEncoder()
        e.outputFormat = .binary
        return try e.encode(self)
    }

    static func decode(_ d: Data) throws -> MultiCamMessage {
        try PropertyListDecoder().decode(MultiCamMessage.self, from: d)
    }
}
