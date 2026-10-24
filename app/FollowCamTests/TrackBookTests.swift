import CoreGraphics
import XCTest
@testable import FollowCam

final class TrackBookTests: XCTestCase {
    private func det(_ cls: HooperClass, _ x: CGFloat, _ y: CGFloat, w: CGFloat = 0.1, h: CGFloat = 0.2,
                     conf: Float = 0.9) -> Detection {
        Detection(cls: cls, confidence: conf, box: CGRect(x: x, y: y, width: w, height: h))
    }

    func testIDsStayWithTheirPlayersWhenOrderChanges() {
        var book = TrackBook()
        _ = book.update([det(.player, 0.1, 0.3), det(.player, 0.6, 0.3)], at: 0)
        let a = book.update([det(.player, 0.11, 0.3), det(.player, 0.61, 0.3)], at: 0.033)
        // same players, detector order swapped
        let b = book.update([det(.player, 0.62, 0.3), det(.player, 0.12, 0.3)], at: 0.066)
        let leftA = a.first { $0.box.minX < 0.3 }!.id, leftB = b.first { $0.box.minX < 0.3 }!.id
        XCTAssertEqual(leftA, leftB)
        XCTAssertEqual(Set(a.map(\.id)), Set(b.map(\.id)))
    }

    func testRefereeFlipKeepsIDAndMajorityClass() {
        var book = TrackBook()
        _ = book.update([det(.player, 0.4, 0.3)], at: 0)
        let a = book.update([det(.player, 0.4, 0.3)], at: 0.03)
        let b = book.update([det(.referee, 0.4, 0.3)], at: 0.06)
        XCTAssertEqual(a.first?.id, b.first?.id)
        XCTAssertEqual(b.first?.cls, .player)
    }

    func testBallSurvivesShortGapAndDiesAfterMaxAge() {
        var book = TrackBook()
        let first = book.update([det(.ball, 0.5, 0.5, w: 0.02, h: 0.02)], at: 0)
        XCTAssertEqual(first.count, 1)   // a ball is confirmed on its first sighting
        _ = book.update([], at: 0.3)
        let back = book.update([det(.ball, 0.52, 0.5, w: 0.02, h: 0.02)], at: 0.35)
        XCTAssertEqual(back.first?.id, first.first?.id)
        _ = book.update([], at: 1.0)
        XCTAssertTrue(book.tracks.filter { $0.cls == .ball }.isEmpty)
    }

    func testPredictionFollowsVelocityAndIsCapped() {
        var book = TrackBook()
        _ = book.update([det(.player, 0.10, 0.3)], at: 0)
        _ = book.update([det(.player, 0.11, 0.3)], at: 0.1)   // 0.1 per second to the right
        let p = book.predicted(at: 0.2).first!
        XCTAssertEqual(p.box.minX, 0.12, accuracy: 0.002)
        let capped = book.predicted(at: 5).first!
        XCTAssertEqual(capped.box.minX, 0.11 + 0.1 * TrackBook.maxPredict, accuracy: 0.002)
    }

    func testCrossingPlayersKeepTheirIDs() {
        var book = TrackBook()
        var ids: [Int: CGFloat] = [:]
        for step in 0...10 {
            let t = Double(step) * 0.033
            let dx = CGFloat(step) * 0.01
            let out = book.update([det(.player, 0.30 + dx, 0.3), det(.player, 0.50 - dx, 0.3, h: 0.25)], at: t)
            if step == 1 { for tr in out { ids[tr.id] = tr.box.height } }
        }
        for tr in book.tracks { XCTAssertEqual(ids[tr.id], tr.box.height) }
    }
}
