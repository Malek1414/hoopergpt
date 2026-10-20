import CoreGraphics
import Foundation

/// What the rig follows when nobody has tapped a target, from one frame's detections.
///
/// The ball first. When it is hidden (a crossover, a body in the way) its path is predicted for a
/// moment, then the rig follows the player nearest to where it was (the handler), then the middle
/// of the players. Referees and hoops are never followed: the trained detector still calls some
/// referees players, and a hoop never moves. A ball that jumps across the frame right after the
/// last one is a spare ball on the sideline or a false hit, and is ignored until the real one is
/// gone long enough.
struct AutoFollow {
    enum Source: Equatable {
        case ball, predicted, handler, players
    }

    struct Target: Equatable {
        let x: Double
        let source: Source
    }

    static let predictFor: TimeInterval = 0.6
    static let handlerFor: TimeInterval = 2.0
    /// Within `continuityWindow` of the last ball, a candidate farther than this is not the same ball.
    static let maxJump = 0.35
    static let continuityWindow: TimeInterval = 0.3
    static let maxSpeed = 2.0   // frame widths per second; clamps the prediction

    /// 1 = no smoothing; lower eases toward each new target so a source switch does not jerk the servo.
    let smoothing: Double
    private var lastBall: CGPoint?
    private var lastBallTime: TimeInterval = -.infinity
    private var velocityX = 0.0
    private var smoothedX: Double?

    init(smoothing: Double = 0.5) {
        self.smoothing = smoothing
    }

    mutating func update(_ detections: [Detection], at now: TimeInterval) -> Target? {
        if let ball = pickBall(detections.filter { $0.cls == .ball }, now: now) {
            let p = CGPoint(x: ball.box.midX, y: ball.box.midY)
            if let last = lastBall, now > lastBallTime {
                let v = Double(p.x - last.x) / (now - lastBallTime)
                velocityX = max(-Self.maxSpeed, min(Self.maxSpeed, v))
            }
            lastBall = p
            lastBallTime = now
            return smoothed(Double(p.x), .ball)
        }
        let since = now - lastBallTime
        if let last = lastBall, since < Self.predictFor {
            return smoothed(max(0, min(1, Double(last.x) + velocityX * since)), .predicted)
        }
        let players = detections.filter { $0.cls == .player }
        if let last = lastBall, since < Self.handlerFor,
           let near = players.min(by: { distance($0, last) < distance($1, last) }) {
            return smoothed(Double(near.box.midX), .handler)
        }
        if !players.isEmpty {
            let xs = players.map { Double($0.box.midX) }.sorted()
            return smoothed(xs[xs.count / 2], .players)
        }
        smoothedX = nil
        return nil
    }

    private func pickBall(_ balls: [Detection], now: TimeInterval) -> Detection? {
        guard let last = lastBall, now - lastBallTime < Self.continuityWindow else {
            return balls.max(by: { $0.confidence < $1.confidence })
        }
        return balls.filter { distance($0, last) <= Self.maxJump }
            .min(by: { distance($0, last) < distance($1, last) })
    }

    private func distance(_ d: Detection, _ p: CGPoint) -> Double {
        Double(hypot(d.box.midX - p.x, d.box.midY - p.y))
    }

    private mutating func smoothed(_ x: Double, _ source: Source) -> Target {
        let s = smoothedX.map { $0 + smoothing * (x - $0) } ?? x
        smoothedX = s
        return Target(x: s, source: source)
    }
}
