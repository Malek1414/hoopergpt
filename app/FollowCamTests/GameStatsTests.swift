import XCTest
@testable import FollowCam

/// Whole-game scripts at 10 fps. Players 3, 7, 9 stand at x 0.3 / 0.5 / 0.7 (boxes 0.2 tall, y 0.1-0.3);
/// the left hoop is at x 0.125, the right one at x 0.875 (rim line y 0.64).
final class GameStatsTests: XCTestCase {
    private static let left = CGRect(x: 0.10, y: 0.60, width: 0.05, height: 0.04)
    private static let right = CGRect(x: 0.85, y: 0.60, width: 0.05, height: 0.04)
    private static let xs: [Int: CGFloat] = [3: 0.3, 7: 0.5, 9: 0.7]
    private static let players = xs.map { id, x in
        Track(id: id, cls: .player, box: CGRect(x: x - 0.05, y: 0.1, width: 0.1, height: 0.2),
              velocity: .zero, confidence: 0.9, hits: 5, lastSeen: 0)
    }

    private struct Script {
        var stats: GameStats
        var tick = 0
        var events: [GameEvent] = []

        mutating func frame(_ ball: CGPoint?) {
            let box = ball.map { CGRect(x: $0.x - 0.01, y: $0.y - 0.01, width: 0.02, height: 0.02) }
            events += stats.push(GameFrame(t: Double(tick) / 10, ball: box, players: GameStatsTests.players,
                                           hoops: [GameStatsTests.left, GameStatsTests.right]))
            tick += 1
        }

        mutating func hold(_ id: Int, _ seconds: Double) {
            for _ in 0..<Int((seconds * 10).rounded()) { frame(CGPoint(x: GameStatsTests.xs[id]! + 0.03, y: 0.25)) }
        }

        mutating func noBall(_ seconds: Double) {
            for _ in 0..<Int((seconds * 10).rounded()) { frame(nil) }
        }

        /// Flight relative to the hoop centre and rim line; up sighting at the third sample.
        mutating func shoot(at hoop: CGRect, made: Bool) {
            var path: [(CGFloat, CGFloat)] = [(-0.20, -0.10), (-0.15, -0.02), (-0.09, 0.06), (-0.05, 0.10), (-0.02, 0.07)]
            path += made ? [(0.0, -0.01)] : [(0.06, -0.01), (0.08, -0.05), (0.10, -0.08), (0.11, -0.10), (0.12, -0.11), (0.12, -0.12)]
            for (dx, dy) in path { frame(CGPoint(x: hoop.midX + dx, y: hoop.maxY + dy)) }
        }
    }

    private func line(_ s: GameStats, _ id: String) -> PlayerLine? { s.players.first { $0.id == id } }

    private func shotID(_ s: GameStats) -> UUID? {
        for e in s.events.reversed() { if case let .shot(id, _, _, _) = e { return id } }
        return nil
    }

    func testMadeShotScoresTwoForTheTeamOfTheHoopSide() {
        var g = Script(stats: GameStats())
        g.hold(7, 1)
        XCTAssertEqual(g.stats.holder, 7)
        g.shoot(at: Self.left, made: true)
        g.noBall(1)
        XCTAssertEqual(g.stats.score.home, 2)
        XCTAssertEqual(g.stats.score.away, 0)
        let p7 = line(g.stats, "P7")
        XCTAssertEqual(p7?.pts, 2)
        XCTAssertEqual(p7?.fgm, 1)
        XCTAssertEqual(p7?.fga, 1)
        XCTAssertEqual(p7?.team, .home)                          // inherited from the basket

        g.hold(9, 1)
        g.shoot(at: Self.right, made: true)
        g.noBall(1)
        XCTAssertEqual(g.stats.score.away, 2)
        XCTAssertEqual(line(g.stats, "P9")?.team, .away)
    }

    func testHomeShootsRightSwapsTheTeam() {
        var g = Script(stats: GameStats(homeShootsLeft: false))
        g.hold(7, 1)
        g.shoot(at: Self.left, made: true)
        g.noBall(1)
        XCTAssertEqual(g.stats.score.away, 2)
        XCTAssertEqual(g.stats.score.home, 0)
    }

    func testMissThenReboundAndNoPoints() {
        var g = Script(stats: GameStats())
        g.hold(7, 1)
        g.shoot(at: Self.left, made: false)
        g.noBall(0.5)
        g.hold(9, 1)
        XCTAssertEqual(g.stats.score.home + g.stats.score.away, 0)
        XCTAssertEqual(line(g.stats, "P7")?.fga, 1)
        XCTAssertEqual(line(g.stats, "P7")?.fgm, 0)
        XCTAssertEqual(line(g.stats, "P9")?.reb, 1)
    }

    func testAssistOnAPassWithinThreeSecondsOnly() {
        var g = Script(stats: GameStats())
        g.hold(3, 1)
        g.hold(7, 1)
        g.shoot(at: Self.left, made: true)
        g.noBall(2)
        XCTAssertEqual(line(g.stats, "P3")?.ast, 1)

        var late = Script(stats: GameStats())
        late.hold(3, 1)
        late.hold(7, 4)
        late.shoot(at: Self.left, made: true)
        late.noBall(2)
        XCTAssertEqual(late.stats.score.home, 2)
        XCTAssertNil(line(late.stats, "P3"))                     // no stats, no line
    }

    func testSetPointsUndoAndManual() throws {
        var g = Script(stats: GameStats())
        g.hold(7, 1)
        g.shoot(at: Self.left, made: true)
        g.noBall(1)
        let id = try XCTUnwrap(shotID(g.stats))
        g.stats.setPoints(3, shot: id)
        XCTAssertEqual(g.stats.score.home, 3)
        XCTAssertEqual(line(g.stats, "P7")?.pts, 3)
        g.stats.setPoints(0, shot: id)
        XCTAssertEqual(g.stats.score.home, 0)
        XCTAssertEqual(line(g.stats, "P7")?.fga, 1)
        XCTAssertEqual(line(g.stats, "P7")?.fgm, 0)

        g.stats.addManual(team: .away, points: 3)
        XCTAssertEqual(g.stats.score.away, 3)
        g.stats.undoLast()                                       // the manual basket
        XCTAssertEqual(g.stats.score.away, 0)
        g.stats.undoLast()                                       // the shot
        XCTAssertNil(line(g.stats, "P7"))
        XCTAssertEqual(g.stats.events, [])
    }

    func testSameNumberAndTeamMergeIntoOneLine() {
        var g = Script(stats: GameStats())
        for t in [3, 7] {
            g.stats.setNumber(23, track: t)
            g.stats.setTeam(.home, track: t)
        }
        g.hold(3, 1)
        g.shoot(at: Self.left, made: true)
        g.noBall(2)
        g.hold(7, 1)
        g.shoot(at: Self.left, made: true)
        g.noBall(2)
        let lines = g.stats.players
        XCTAssertEqual(lines.map(\.id), ["#23"])
        XCTAssertEqual(lines.first?.trackIDs, [3, 7])
        XCTAssertEqual(lines.first?.pts, 4)
        XCTAssertEqual(lines.first?.fga, 2)
    }
}
