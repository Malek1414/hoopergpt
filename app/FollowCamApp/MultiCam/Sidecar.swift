import Foundation

/// Written next to every multi-cam clip as `<clip>.hooper.json`, so the clips of one session can be
/// lined up later: `record_start_host_ms` is when this phone started recording, in host time.
struct Sidecar: Codable, Equatable {
    var schema = 1
    let session: UUID
    let view: UUID
    let device: String
    let hostOffsetMs: Double
    let hostOffsetErrMs: Double
    let recordStartHostMs: Double
    let fps: Int
    let width: Int
    let height: Int
    let orientation: String
    let label: String

    enum CodingKeys: String, CodingKey {
        case schema, session, view, device
        case hostOffsetMs = "host_offset_ms"
        case hostOffsetErrMs = "host_offset_err_ms"
        case recordStartHostMs = "record_start_host_ms"
        case fps, width, height, orientation, label
    }

    /// Writes `<clip without extension>.hooper.json` in the clip's folder and returns its URL.
    @discardableResult
    func write(nextTo clip: URL) throws -> URL {
        let name = clip.deletingPathExtension().lastPathComponent + ".hooper.json"
        let url = clip.deletingLastPathComponent().appendingPathComponent(name)
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        try e.encode(self).write(to: url, options: .atomic)
        return url
    }
}
