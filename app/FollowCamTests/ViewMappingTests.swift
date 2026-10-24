import CoreGraphics
import XCTest
@testable import FollowCam

final class ViewMappingTests: XCTestCase {
    // iPhone 16 portrait: 1080 x 1920 frame, 393 x 852 pt view, 43.06 pt cropped per side.
    let m = ViewMapping(imageSize: CGSize(width: 1080, height: 1920), viewSize: CGSize(width: 393, height: 852))

    func testCropOffsetOnTheWideAxis() {
        let tl = m.viewPoint(fromVision: CGPoint(x: 0, y: 1))
        XCTAssertEqual(tl.x, -43.125, accuracy: 0.01)
        XCTAssertEqual(tl.y, 0, accuracy: 0.01)
        let br = m.viewPoint(fromVision: CGPoint(x: 1, y: 0))
        XCTAssertEqual(br.x, 393 + 43.125, accuracy: 0.01)
        XCTAssertEqual(br.y, 852, accuracy: 0.01)
    }

    func testCentreMapsToCentre() {
        let c = m.viewPoint(fromVision: CGPoint(x: 0.5, y: 0.5))
        XCTAssertEqual(c.x, 196.5, accuracy: 0.01)
        XCTAssertEqual(c.y, 426, accuracy: 0.01)
    }

    func testRectFlipsYAndScales() {
        let r = m.viewRect(fromVision: CGRect(x: 0.25, y: 0.5, width: 0.1, height: 0.25))
        XCTAssertEqual(r.minY, 213, accuracy: 0.01)          // top of the box = y 0.75 from the bottom
        XCTAssertEqual(r.height, 213, accuracy: 0.01)
        XCTAssertEqual(r.width, 47.925, accuracy: 0.01)
    }

    func testRoundTrip() {
        let p = CGPoint(x: 0.83, y: 0.21)
        let back = m.visionPoint(fromView: m.viewPoint(fromVision: p))
        XCTAssertEqual(back.x, p.x, accuracy: 1e-9)
        XCTAssertEqual(back.y, p.y, accuracy: 1e-9)
    }

    func testLandscapeCropsTheHeight() {
        let l = ViewMapping(imageSize: CGSize(width: 1920, height: 1080), viewSize: CGSize(width: 852, height: 393))
        let tl = l.viewPoint(fromVision: CGPoint(x: 0, y: 1))
        XCTAssertEqual(tl.x, 0, accuracy: 0.01)
        XCTAssertEqual(tl.y, -(852.0 / 1920 * 1080 - 393) / 2, accuracy: 0.01)
    }

    func testFitShowsTheWholeLandscapeClipWithBars() {
        let f = ViewMapping(imageSize: CGSize(width: 1280, height: 720), viewSize: CGSize(width: 393, height: 852), fit: true)
        let tl = f.viewPoint(fromVision: CGPoint(x: 0, y: 1))
        let br = f.viewPoint(fromVision: CGPoint(x: 1, y: 0))
        XCTAssertEqual(tl.x, 0, accuracy: 0.01)
        XCTAssertEqual(br.x, 393, accuracy: 0.01)
        let h = 393.0 * 720 / 1280
        XCTAssertEqual(tl.y, (852 - h) / 2, accuracy: 0.01)
        XCTAssertEqual(br.y, (852 + h) / 2, accuracy: 0.01)
        let back = f.visionPoint(fromView: f.viewPoint(fromVision: CGPoint(x: 0.3, y: 0.6)))
        XCTAssertEqual(back.x, 0.3, accuracy: 1e-9)
        XCTAssertEqual(back.y, 0.6, accuracy: 1e-9)
    }
}
