import XCTest
@testable import FollowCam

/// NTP-style offset from ping/pong round trips. A trip whose two legs differ skews its offset by
/// half the difference; slow trips are usually the lopsided ones, so the lowest-RTT samples win.
final class ClockSyncTests: XCTestCase {
    private let trueOffset = 12_345.6   // host - local, ms

    /// A round trip that left at local `t0`, took `out` ms to the host, `back` ms home, and spent
    /// 1 ms on the host.
    private func sample(_ t0: Double, out: Double, back: Double) -> ClockSample {
        let t1 = t0 + out + trueOffset
        let t2 = t1 + 1
        let t3 = t2 - trueOffset + back
        return ClockSample(t0: t0, t1: t1, t2: t2, t3: t3)
    }

    func testEmpty() {
        let c = ClockSync()
        XCTAssertNil(c.offsetMs)
        XCTAssertNil(c.errorMs)
        XCTAssertEqual(c.count, 0)
    }

    func testLowestRTTSamplesRecoverTheOffsetDespiteLopsidedSlowTrips() {
        var c = ClockSync()
        // Five quick, nearly symmetric trips (offset errors -0.5...+0.5 ms) ...
        let quick: [(Double, Double)] = [(2, 3), (3, 2), (2.5, 2.5), (2, 2.8), (3.1, 2.4)]
        // ... and slow, lopsided ones (offset errors up to 30 ms).
        let slow: [(Double, Double)] = [(60, 5), (40, 4), (5, 45), (70, 10), (35, 3), (80, 6)]
        var t = 1_000.0
        for (o, b) in slow + quick {
            c.add(sample(t, out: o, back: b))
            t += 100
        }
        XCTAssertEqual(c.count, 11)
        XCTAssertEqual(c.offsetMs ?? 0, trueOffset, accuracy: 1)

        // A plain mean would be far off, which is why the filter matters.
        let meanOffset = (slow + quick).map { trueOffset + ($0.0 - $0.1) / 2 }.reduce(0, +) / 11
        XCTAssertGreaterThan(abs(meanOffset - trueOffset), 5)
    }

    func testErrorIsHalfTheMedianRTTOfTheBestSamples() {
        var c = ClockSync()
        // RTTs 4, 5, 6, 7, 8 are the best five; 30 and 50 are ignored. Median 6 -> error 3.
        for (i, rtt) in [30.0, 4, 50, 5, 6, 7, 8].enumerated() {
            c.add(sample(Double(i) * 100, out: rtt / 2, back: rtt / 2))
        }
        XCTAssertEqual(c.errorMs ?? 0, 3, accuracy: 1e-9)
        XCTAssertEqual(c.offsetMs ?? 0, trueOffset, accuracy: 1e-9)
    }

    func testFewerThanFiveSamplesUsesAllOfThem() {
        var c = ClockSync()
        c.add(sample(0, out: 4, back: 2))     // offset +1, rtt 6
        c.add(sample(100, out: 2, back: 12))  // offset -5, rtt 14
        c.add(sample(200, out: 3, back: 3))   // offset 0, rtt 6
        XCTAssertEqual(c.count, 3)
        XCTAssertEqual(c.offsetMs ?? 99, trueOffset + 0, accuracy: 1e-9)   // median of +1, -5, 0
        XCTAssertEqual(c.errorMs ?? 99, 3, accuracy: 1e-9)                 // median rtt 6 / 2

        var two = ClockSync()
        two.add(sample(0, out: 4, back: 2))   // +1
        two.add(sample(100, out: 2, back: 4)) // -1
        XCTAssertEqual(two.offsetMs ?? 99, trueOffset, accuracy: 1e-9)      // mean of the middle two
    }

    func testOldSamplesAgeOutSoResyncsFollowDrift() {
        var c = ClockSync()
        for i in 0..<ClockSync.capacity {
            c.add(sample(Double(i) * 100, out: 1, back: 1))   // fast trips at the old offset
        }
        let drifted = ClockSample(t0: 0, t1: trueOffset + 20 + 5, t2: trueOffset + 20 + 6, t3: 11)
        for _ in 0..<ClockSync.capacity { c.add(drifted) }   // slower trips, clock moved by 20 ms
        XCTAssertEqual(c.count, ClockSync.capacity)
        XCTAssertEqual(c.offsetMs ?? 0, drifted.offset, accuracy: 1e-9)
    }
}
