import XCTest
@testable import FollowCam

/// 100 ms slots in host time. Slot k covers [k*100, (k+1)*100).
final class CoverageFusionTests: XCTestCase {
    private let a = UUID()
    private let b = UUID()

    private func sighting(_ v: UUID, slot: Int, _ conf: Float?, offsetMs: Double = 50) -> Sighting {
        Sighting(view: v, hostMs: Double(slot) * 100 + offsetMs,
                 ball: conf == nil ? nil : CGRect(x: 0.5, y: 0.5, width: 0.02, height: 0.02),
                 ballConfidence: conf, players: 4)
    }

    private func fusion(_ seen: [(UUID, ClosedRange<Int>, Float)]) -> CoverageFusion {
        var f = CoverageFusion()
        for (v, r, c) in seen { for k in r { f.add(sighting(v, slot: k, c)) } }
        return f
    }

    func testTwoViewsCoverMoreThanEitherAlone() {
        var f = fusion([(a, 0...5, 0.8), (b, 4...8, 0.7)])
        f.add(sighting(b, slot: 9, nil))   // seen by nobody
        let r = f.report(fromMs: 0, toMs: 1000)
        XCTAssertEqual(r.combined, 0.9, accuracy: 1e-9)
        XCTAssertEqual(r.perView[a] ?? 0, 0.6, accuracy: 1e-9)
        XCTAssertEqual(r.perView[b] ?? 0, 0.5, accuracy: 1e-9)
        XCTAssertGreaterThan(r.combined, max(r.perView[a] ?? 1, r.perView[b] ?? 1))
        XCTAssertEqual(f.views, [a, b])
    }

    func testLongestGaps() {
        let f = fusion([(a, 0...1, 0.8), (a, 6...9, 0.8), (b, 3...3, 0.6)])
        let r = f.report(fromMs: 0, toMs: 1000)
        XCTAssertEqual(r.longestGapS, 0.2, accuracy: 1e-9)                  // slots 4-5
        XCTAssertEqual(r.longestGapPerViewS[a] ?? 0, 0.4, accuracy: 1e-9)   // slots 2-5
        XCTAssertEqual(r.longestGapPerViewS[b] ?? 0, 0.6, accuracy: 1e-9)   // slots 4-9
    }

    func testKeepsTheBestSightingOfAViewInASlot() {
        var f = CoverageFusion()
        for k in 0...4 {
            f.add(sighting(a, slot: k, 0.8, offsetMs: 10))
            f.add(sighting(a, slot: k, 0.3, offsetMs: 60))   // a worse frame later in the same slot
            f.add(sighting(b, slot: k, 0.7))
        }
        XCTAssertEqual(f.report(fromMs: 0, toMs: 500).timeline,
                       [.init(startMs: 0, endMs: 500, view: a)])
    }

    func testASmallLeadDoesNotFlap() {
        var seen: [(UUID, ClosedRange<Int>, Float)] = [(a, 0...0, 0.8), (b, 0...0, 0.7)]
        for k in 1...9 { seen += [(a, k...k, k % 2 == 0 ? 0.70 : 0.72), (b, k...k, k % 2 == 0 ? 0.75 : 0.77)] }   // b ahead by 0.05
        let r = fusion(seen).report(fromMs: 0, toMs: 1000)
        XCTAssertEqual(r.timeline, [.init(startMs: 0, endMs: 1000, view: a)])
    }

    func testAClearLeadSwitchesAfterThreeSlots() {
        // a best in slots 0-1; from slot 2 on b leads by 0.15, so b takes over at slot 4.
        let f = fusion([(a, 0...1, 0.8), (b, 0...1, 0.5), (a, 2...9, 0.6), (b, 2...9, 0.75)])
        XCTAssertEqual(f.report(fromMs: 0, toMs: 1000).timeline,
                       [.init(startMs: 0, endMs: 400, view: a), .init(startMs: 400, endMs: 1000, view: b)])
    }

    func testAnUncoveredSlotBreaksTheStreakAndTheSegment() {
        // b leads in slots 1-2, nobody sees the ball in slot 3, b leads again in 4-5: never 3 in a row.
        let f = fusion([(a, 0...0, 0.8), (a, 1...2, 0.5), (b, 1...2, 0.9), (a, 4...5, 0.5), (b, 4...5, 0.9)])
        XCTAssertEqual(f.report(fromMs: 0, toMs: 600).timeline,
                       [.init(startMs: 0, endMs: 300, view: a), .init(startMs: 400, endMs: 600, view: a)])
    }

    func testReportCountsOnlyTheSlotsInTheWindow() {
        let f = fusion([(a, 0...11, 0.8), (b, 20...25, 0.9)])
        let r = f.report(fromMs: 250, toMs: 750)          // slots 2...7, all seen by a
        XCTAssertEqual(r.combined, 1, accuracy: 1e-9)
        XCTAssertEqual(r.perView[b] ?? 1, 0, accuracy: 1e-9)
        XCTAssertEqual(r.timeline, [.init(startMs: 250, endMs: 750, view: a)])   // clamped to the window

        let later = f.report(fromMs: 1200, toMs: 2000)   // slots 12...19: nobody
        XCTAssertEqual(later.combined, 0)
        XCTAssertEqual(later.longestGapS, 0.8, accuracy: 1e-9)
        XCTAssertEqual(later.timeline, [])

        let empty = f.report(fromMs: 500, toMs: 500)
        XCTAssertEqual(empty.combined, 0)
        XCTAssertEqual(empty.timeline, [])
    }

    func testLiveBestViewFollowsTheNewestSlotWithHysteresis() {
        var f = CoverageFusion()
        XCTAssertNil(f.liveBestView)
        f.add(sighting(a, slot: 0, 0.8))
        f.add(sighting(b, slot: 0, 0.5))
        XCTAssertEqual(f.liveBestView, a)
        // b leads by 0.15 from slot 1: still a after slots 1 and 2, b after slot 3.
        for (k, expected) in [(1, a), (2, a), (3, b), (4, b)] {
            f.add(sighting(a, slot: k, 0.6))
            f.add(sighting(b, slot: k, 0.75))
            XCTAssertEqual(f.liveBestView, expected, "slot \(k)")
        }
        f.add(sighting(a, slot: 5, nil))
        XCTAssertNil(f.liveBestView)   // nobody sees the ball right now
        f.add(sighting(a, slot: 6, 0.9))
        XCTAssertEqual(f.liveBestView, b)   // a must win 3 slots in a row again
    }
}
