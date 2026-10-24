import XCTest
@testable import FollowCam

final class MultiCamMessageTests: XCTestCase {
    private let view = UUID()

    private func roundTrip(_ m: MultiCamMessage, file: StaticString = #filePath, line: UInt = #line) throws {
        XCTAssertEqual(try MultiCamMessage.decode(m.encoded()), m, file: file, line: line)
    }

    func testEveryCaseSurvivesARoundTrip() throws {
        try roundTrip(.hello(name: "Baseline left", device: "iPhone17,1"))
        try roundTrip(.ping(t0: 123_456.789))
        try roundTrip(.pong(t0: 1.5, t1: 12_000.25, t2: 12_001.75))
        try roundTrip(.record(session: UUID(), startHostMs: 98_765_432.1))
        try roundTrip(.stop)
        try roundTrip(.sighting(Sighting(view: view, hostMs: 5_000.5,
                                         ball: CGRect(x: 0.41, y: 0.22, width: 0.03, height: 0.017),
                                         ballConfidence: 0.83, players: 9)))
        try roundTrip(.sighting(Sighting(view: view, hostMs: 5_100, ball: nil, ballConfidence: nil, players: 0)))
        let jpeg = Data((0..<4_000).map { UInt8(truncatingIfNeeded: $0 &* 31) }) + Data([0, 0, 0xFF, 0xD9])
        try roundTrip(.thumbnail(view: view, jpeg: jpeg))
    }

    func testThumbnailsTravelAsRawBytes() throws {
        let jpeg = Data(repeating: 0xAB, count: 20_000)
        let size = try MultiCamMessage.thumbnail(view: view, jpeg: jpeg).encoded().count
        XCTAssertLessThan(size, jpeg.count + 300)   // base64 would add a third
    }

    func testGarbageDoesNotDecode() {
        XCTAssertThrowsError(try MultiCamMessage.decode(Data("not a message".utf8)))
    }
}
