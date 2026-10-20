import XCTest
@testable import FollowCam

/// What the rig follows when nobody has tapped a target. Smoothing is off (1.0) except in the
/// smoothing test, so each case reads as a plain decision.
final class AutoFollowTests: XCTestCase {
    private func det(_ cls: HooperClass, x: Double, y: Double = 0.5, conf: Float = 0.9) -> Detection {
        Detection(cls: cls, confidence: conf, box: CGRect(x: x - 0.02, y: y - 0.02, width: 0.04, height: 0.04))
    }

    func testFollowsTheBall() {
        var f = AutoFollow(smoothing: 1)
        let t = f.update([det(.player, x: 0.2), det(.ball, x: 0.7)], at: 0)
        XCTAssertEqual(t?.source, .ball)
        XCTAssertEqual(t?.x ?? 0, 0.7, accuracy: 1e-9)
    }

    func testNeverFollowsRefereesOrHoops() {
        var f = AutoFollow(smoothing: 1)
        XCTAssertNil(f.update([det(.referee, x: 0.3), det(.hoop, x: 0.8)], at: 0))
    }

    func testAHiddenBallIsPredictedForAMoment() {
        var f = AutoFollow(smoothing: 1)
        _ = f.update([det(.ball, x: 0.40)], at: 0.0)
        _ = f.update([det(.ball, x: 0.50)], at: 0.1)        // moving right at 1.0 per second
        let t = f.update([], at: 0.3)
        XCTAssertEqual(t?.source, .predicted)
        XCTAssertEqual(t?.x ?? 0, 0.70, accuracy: 0.02)
    }

    func testThenTheBallHandlerThenThePlay() {
        var f = AutoFollow(smoothing: 1)
        _ = f.update([det(.ball, x: 0.6)], at: 0)
        let players = [det(.player, x: 0.1), det(.player, x: 0.58), det(.player, x: 0.9), det(.referee, x: 0.6)]
        let handler = f.update(players, at: 1.0)
        XCTAssertEqual(handler?.source, .handler)
        XCTAssertEqual(handler?.x ?? 0, 0.58, accuracy: 1e-9)
        let play = f.update(players, at: 3.0)
        XCTAssertEqual(play?.source, .players)
        XCTAssertEqual(play?.x ?? 0, 0.58, accuracy: 1e-9)   // median, so one player on the far side does not drag it
    }

    func testASpareBallFarAwayDoesNotStealTheFollow() {
        var f = AutoFollow(smoothing: 1)
        _ = f.update([det(.ball, x: 0.30)], at: 0.0)
        let t = f.update([det(.ball, x: 0.95, conf: 0.95), det(.ball, x: 0.33, conf: 0.6)], at: 0.05)
        XCTAssertEqual(t?.x ?? 0, 0.33, accuracy: 1e-9)
        // A single far jump right after is treated as a false hit: the follow holds on its prediction.
        let jump = f.update([det(.ball, x: 0.95)], at: 0.1)
        XCTAssertEqual(jump?.source, .predicted)
    }

    func testSmoothingEasesTowardANewTarget() {
        var f = AutoFollow(smoothing: 0.5)
        _ = f.update([det(.ball, x: 0.4)], at: 0)
        let t = f.update([det(.ball, x: 0.6)], at: 0.05)
        XCTAssertEqual(t?.x ?? 0, 0.5, accuracy: 1e-9)
    }
}
