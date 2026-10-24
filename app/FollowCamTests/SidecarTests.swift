import XCTest
@testable import FollowCam

final class SidecarTests: XCTestCase {
    private let sidecar = Sidecar(session: UUID(), view: UUID(), device: "iPhone17,1",
                                  hostOffsetMs: 12.4, hostOffsetErrMs: 3.1, recordStartHostMs: 1_758_030_000_123,
                                  fps: 30, width: 1920, height: 1080, orientation: "landscape", label: "baseline left")

    func testJSONKeysAreSnakeCase() throws {
        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(sidecar)) as? [String: Any]
        XCTAssertEqual(Set(json?.keys ?? [:].keys), [
            "schema", "session", "view", "device", "host_offset_ms", "host_offset_err_ms",
            "record_start_host_ms", "fps", "width", "height", "orientation", "label",
        ])
        XCTAssertEqual(json?["schema"] as? Int, 1)
        XCTAssertEqual(json?["host_offset_ms"] as? Double, 12.4)
    }

    func testWritesNextToTheClip() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = try sidecar.write(nextTo: dir.appendingPathComponent("game_0412.mov"))
        XCTAssertEqual(url.lastPathComponent, "game_0412.hooper.json")
        XCTAssertEqual(url.deletingLastPathComponent().standardizedFileURL, dir.standardizedFileURL)
        XCTAssertEqual(try JSONDecoder().decode(Sidecar.self, from: Data(contentsOf: url)), sidecar)
    }
}
