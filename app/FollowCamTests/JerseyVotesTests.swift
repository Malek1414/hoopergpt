import XCTest
@testable import FollowCam

final class JerseyVotesTests: XCTestCase {
    func testTwoGoodReadsSettleTheNumber() {
        var v = JerseyVotes()
        XCTAssertTrue(v.needsRead(4))
        v.add(track: 4, reads: [("23", 0.9)])
        XCTAssertNil(v.number(for: 4))                           // one read is not enough
        v.add(track: 4, reads: [(" 23 ", 0.8)])
        XCTAssertEqual(v.number(for: 4), 23)
        XCTAssertFalse(v.needsRead(4))
    }

    func testRejectsThreeDigitsLowConfidenceAndLetters() {
        var v = JerseyVotes()
        for _ in 0..<3 { v.add(track: 1, reads: [("123", 0.9), ("23", 0.3), ("2B", 0.9)]) }
        XCTAssertNil(v.number(for: 1))
    }

    func testSplitVotesStayOpenUntilSixtyPercent() {
        var v = JerseyVotes()
        v.add(track: 2, reads: [("23", 0.8), ("45", 0.8)])
        v.add(track: 2, reads: [("23", 0.8), ("45", 0.8)])
        XCTAssertNil(v.number(for: 2))                           // 50 %
        v.add(track: 2, reads: [("23", 0.9)])
        XCTAssertEqual(v.number(for: 2), 23)                     // 2.5 / 4.1 = 61 %
    }

    func testOneDigitInsideATwoDigitReadIsHalfAVote() {
        var v = JerseyVotes()
        v.add(track: 3, reads: [("5", 0.9), ("55", 0.6)])
        v.add(track: 3, reads: [("55", 0.6)])
        XCTAssertEqual(v.number(for: 3), 55)
        v.add(track: 6, reads: [("07", 0.9), ("7", 0.8)])
        XCTAssertEqual(v.number(for: 6), 7)
    }

    func testAtMostTwelveReadsPerTrack() {
        var v = JerseyVotes()
        for _ in 0..<11 { v.add(track: 5, reads: []) }
        XCTAssertTrue(v.needsRead(5))
        v.add(track: 5, reads: [])
        XCTAssertFalse(v.needsRead(5))
    }

    func testTorsoIsRowsFifteenToSixtyPercentFromTheTop() {
        let t = JerseyReader.torsoRect(of: CGRect(x: 0.2, y: 0.1, width: 0.1, height: 0.4))
        XCTAssertEqual(t.minX, 0.2, accuracy: 1e-9)
        XCTAssertEqual(t.width, 0.1, accuracy: 1e-9)
        XCTAssertEqual(t.minY, 0.26, accuracy: 1e-9)             // top 0.5 - 0.60 * 0.4
        XCTAssertEqual(t.maxY, 0.44, accuracy: 1e-9)             // top 0.5 - 0.15 * 0.4
    }
}
