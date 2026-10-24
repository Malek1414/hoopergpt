import XCTest
@testable import FollowCam

/// Possession hysteresis at 30 fps. Players are 0.2 tall, centred at y 0.3.
final class PossessionTests: XCTestCase {
    private static let players = [1: CGFloat(0.2), 2: CGFloat(0.8)].map { id, x in
        Track(id: id, cls: .player, box: CGRect(x: x - 0.05, y: 0.2, width: 0.1, height: 0.2),
              velocity: .zero, confidence: 0.9, hits: 5, lastSeen: 0)
    }

    private func ball(near id: Int?) -> CGRect {
        let c: CGPoint = id == 1 ? CGPoint(x: 0.22, y: 0.32) : id == 2 ? CGPoint(x: 0.78, y: 0.32) : CGPoint(x: 0.5, y: 0.9)
        return CGRect(x: c.x - 0.01, y: c.y - 0.01, width: 0.02, height: 0.02)
    }

    /// Frames from tick `from` (inclusive) to `to` (exclusive), t = tick / 30.
    private func run(_ p: inout PossessionTracker, _ from: Int, _ to: Int, near id: Int?, ball: Bool = true) -> [PossessionChange] {
        (from..<to).compactMap { i in
            p.push(GameFrame(t: Double(i) / 30, ball: ball ? self.ball(near: id) : nil, players: Self.players, hoops: []))
        }
    }

    func testFirstHolderAfterPointTwoSeconds() {
        var p = PossessionTracker()
        XCTAssertEqual(run(&p, 0, 5, near: 1), [])               // 0.13 s
        XCTAssertNil(p.holder)
        XCTAssertEqual(run(&p, 5, 10, near: 1), [PossessionChange(from: nil, to: 1, t: 0)])
        XCTAssertEqual(p.holder, 1)
    }

    func testFlickerUnderPointTwoSecondsKeepsTheHolder() {
        var p = PossessionTracker()
        _ = run(&p, 0, 15, near: 1)
        XCTAssertEqual(run(&p, 15, 20, near: 2), [])             // 0.13 s near player 2
        XCTAssertEqual(run(&p, 20, 30, near: 1), [])
        XCTAssertEqual(p.holder, 1)
        XCTAssertEqual(run(&p, 30, 40, near: 2), [PossessionChange(from: 1, to: 2, t: 1.0)])
        XCTAssertEqual(p.holder, 2)
    }

    func testLooseBallNeedsHalfASecond() {
        var p = PossessionTracker()
        _ = run(&p, 0, 15, near: 1)
        XCTAssertEqual(run(&p, 15, 27, near: nil), [])           // 0.37 s loose
        XCTAssertEqual(run(&p, 27, 30, near: 1), [])
        XCTAssertEqual(run(&p, 30, 50, near: nil), [PossessionChange(from: 1, to: nil, t: 1.0)])
        XCTAssertNil(p.holder)
    }

    func testFramesWithoutABallCarryTheState() {
        var p = PossessionTracker()
        _ = run(&p, 0, 15, near: 1)
        XCTAssertEqual(run(&p, 15, 75, near: nil, ball: false), [])
        XCTAssertEqual(p.holder, 1)
    }
}
