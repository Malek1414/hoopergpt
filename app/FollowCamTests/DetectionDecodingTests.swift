import XCTest
@testable import FollowCam

/// The detector's raw rows -> Detection, without a model. YOLO26's NMS-free head gives
/// x1, y1, x2, y2 in model-input pixels (origin top-left), then score and class.
final class DetectionDecodingTests: XCTestCase {
    private let thresholds: [HooperClass: Float] = [.player: 0.5, .ball: 0.3, .hoop: 0.4, .referee: 0.5]

    func testRowsBecomeVisionNormalizedBoxes() {
        // A ball at the top-left quarter of a 736x1280 input.
        let rows: [Float] = [0, 0, 368, 640, 0.9, 1]
        let d = Detection.decode(rows, rows: 1, inputWidth: 736, inputHeight: 1280, thresholds: thresholds)
        XCTAssertEqual(d.count, 1)
        XCTAssertEqual(d[0].cls, .ball)
        // Vision: origin bottom-left, so the top half starts at y = 0.5.
        XCTAssertEqual(d[0].box.minX, 0, accuracy: 1e-6)
        XCTAssertEqual(d[0].box.minY, 0.5, accuracy: 1e-6)
        XCTAssertEqual(d[0].box.width, 0.5, accuracy: 1e-6)
        XCTAssertEqual(d[0].box.height, 0.5, accuracy: 1e-6)
    }

    func testEachClassHasItsOwnThreshold() {
        let rows: [Float] = [
            10, 10, 20, 20, 0.35, 1,   // ball above its 0.3 bar: kept
            10, 10, 20, 20, 0.35, 0,   // player below its 0.5 bar: dropped
            10, 10, 20, 20, 0.99, 7,   // unknown class: dropped
            10, 10, 10, 20, 0.99, 2,   // zero width: dropped
        ]
        let d = Detection.decode(rows, rows: 4, inputWidth: 736, inputHeight: 1280, thresholds: thresholds)
        XCTAssertEqual(d.map(\.cls), [.ball])
    }

    func testBoxesAreClampedToTheFrameAndSortedByConfidence() {
        let rows: [Float] = [-50, -50, 100, 100, 0.6, 0,  600, 1200, 800, 1400, 0.9, 0]
        let d = Detection.decode(rows, rows: 2, inputWidth: 736, inputHeight: 1280, thresholds: thresholds)
        XCTAssertEqual(d.map(\.confidence), [0.9, 0.6])
        for det in d {
            XCTAssertGreaterThanOrEqual(det.box.minX, 0)
            XCTAssertGreaterThanOrEqual(det.box.minY, 0)
            XCTAssertLessThanOrEqual(det.box.maxX, 1.0000001)
            XCTAssertLessThanOrEqual(det.box.maxY, 1.0000001)
        }
    }
}
