import XCTest
@testable import FollowCam

/// Shots at a hoop box (0.45, 0.60, 0.05 x 0.04): rim line y 0.64, centre x 0.475, net y 0.56-0.62.
/// Vision space, y up. Samples at 10 fps.
final class ShotDetectorTests: XCTestCase {
    private let hoop = CGRect(x: 0.45, y: 0.60, width: 0.05, height: 0.04)

    /// Release, rise into the up zone at t 0.3, apex, last sample above the rim at t 0.6.
    private let rise: [(CGFloat, CGFloat)] = [(0.30, 0.50), (0.33, 0.58), (0.36, 0.65), (0.39, 0.72),
                                              (0.42, 0.76), (0.45, 0.74), (0.47, 0.68)]

    private func run(_ d: inout ShotDetector, _ pts: [(CGFloat, CGFloat)?], from tick: Int = 0,
                     holder: (Int) -> Int? = { _ in nil }) -> [ShotEvent] {
        pts.enumerated().compactMap { k, p in
            let i = tick + k
            let ball = p.map { CGRect(x: $0.0 - 0.01, y: $0.1 - 0.01, width: 0.02, height: 0.02) }
            return d.push(GameFrame(t: Double(i) / 10, ball: ball, players: [], hoops: [hoop]), holder: holder(i))
        }
    }

    func testMadeWhenTheBallCrossesTheMiddleOfTheRim() {
        var d = ShotDetector()
        let events = run(&d, rise + [(0.478, 0.63), nil, nil, nil, nil, nil, nil, nil, nil])
        XCTAssertEqual(events, [ShotEvent(t: 0.6, made: true, hoop: hoop, shooter: nil)])
    }

    func testMadeWhenASampleIsInTheNet() {
        var d = ShotDetector()
        // last sample above the rim is right of the hoop: the crossing misses, the net sample decides
        let path = Array(rise.prefix(6)) + [(0.53, 0.66), (0.52, 0.63), (0.48, 0.59), nil, nil]
        XCTAssertEqual(run(&d, path), [ShotEvent(t: 0.6, made: true, hoop: hoop, shooter: nil)])
    }

    func testMissWhenTheBallDropsOutsideTheRim() {
        var d = ShotDetector()
        let path = Array(rise.prefix(6)) + [(0.53, 0.66), (0.52, 0.63), (0.56, 0.55), (0.60, 0.45),
                                            (0.63, 0.35), (0.66, 0.25), (0.69, 0.20), (0.70, 0.18)]
        let events = run(&d, path)
        XCTAssertEqual(events, [ShotEvent(t: 0.6, made: false, hoop: hoop, shooter: nil)])
    }

    func testVanishedAtTheRimIsAMiss() {
        var d = ShotDetector()
        let path: [(CGFloat, CGFloat)?] = Array(rise.prefix(5)) + [(0.46, 0.70)] + Array(repeating: nil, count: 10)
        XCTAssertEqual(run(&d, path), [ShotEvent(t: 0.5, made: false, hoop: hoop, shooter: nil)])
    }

    func testCooldownBetweenAttempts() {
        var d = ShotDetector()
        let made = rise + [(0.478, 0.63), nil, nil]
        XCTAssertEqual(run(&d, made).count, 1)                   // event at 0.7
        XCTAssertEqual(run(&d, made, from: 10).count, 0)         // up at 1.3, inside the 1.5 s cooldown
        XCTAssertEqual(run(&d, made, from: 30).count, 1)
    }

    func testAStaticBallNeverCounts() {
        var d = ShotDetector()
        let still = Array(repeating: Optional((CGFloat(0.47), CGFloat(0.70))), count: 30)
        XCTAssertEqual(run(&d, still + [(0.47, 0.59), (0.47, 0.58), nil, nil, nil, nil, nil, nil, nil]), [])
    }

    func testShooterIsTheLastHolderBeforeUp() {
        var d = ShotDetector()
        // holder 7 until t 0.1, then loose; 9 after the up sighting must not take the shot
        let events = run(&d, rise + [(0.478, 0.63)], holder: { $0 <= 1 ? 7 : $0 >= 4 ? 9 : nil })
        XCTAssertEqual(events.first?.shooter, 7)
    }

    func testFramesWithoutAHoopNeverCount() {
        var d = ShotDetector()
        let events = (rise + [(0.478, 0.63), nil, nil, nil, nil, nil, nil, nil]).enumerated().compactMap { i, p in
            d.push(GameFrame(t: Double(i) / 10, ball: p.map { CGRect(x: $0.0 - 0.01, y: $0.1 - 0.01, width: 0.02, height: 0.02) },
                             players: [], hoops: []), holder: nil)
        }
        XCTAssertEqual(events, [])
    }
}
