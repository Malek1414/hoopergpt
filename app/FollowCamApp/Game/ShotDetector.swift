import CoreGraphics
import Foundation

/// A shot attempt. `t` is the last sighting above the rim, `hoop` the hoop box of that frame.
struct ShotEvent: Equatable {
    let t: TimeInterval
    let made: Bool
    let hoop: CGRect
    let shooter: Int?
}

/// Port of vision/stats/shots.py for one live camera, in Vision space (normalized, origin bottom-left,
/// y up: "above the rim" means a larger y). Every test is relative to the hoop of the same frame;
/// the rim line is the top of the hoop box. Frames without a hoop never advance the state.
///
/// - up: ball in the zone `zoneWidth` hoop widths wide, up to `zoneAbove` hoop heights above the rim,
///   and over the last `arcWindow` it moved >= `minMoveWidths` hoop widths (and rose >= `arcMinRise`
///   hoop heights when there are >= 3 samples), so static false balls never count.
/// - attempt: within `attemptWindow` after up the ball is seen below the rim.
/// - made: a sample in the net within `madeWindow` after down, or the segment from the last sample
///   above the rim to the first below crosses the rim line inside the central `rimInner` of the rim.
/// - vanished: last seen near the rim, then unseen for `vanishWindow`: attempt, counted as a miss.
/// - cooldown `cooldown` between attempts.
struct ShotDetector {
    static let zoneWidth: CGFloat = 4
    static let zoneAbove: CGFloat = 4
    static let netDepth: ClosedRange<CGFloat> = 0.5...2.0
    static let rimInner: CGFloat = 0.8
    static let arcWindow: TimeInterval = 1.0
    static let arcMinRise: CGFloat = 1.0
    static let arcMinSamples = 3
    static let minMoveWidths: CGFloat = 0.5
    static let attemptWindow: TimeInterval = 1.5
    static let madeWindow: TimeInterval = 0.5
    static let vanishWindow: TimeInterval = 0.6
    static let nearRimWidths: CGFloat = 1.5
    static let nearRimHeights: CGFloat = 2.5
    static let cooldown: TimeInterval = 1.5
    static let shooterLookback: TimeInterval = 4.0
    static let hoopMatchWidths: CGFloat = 1.5

    private struct Sample { let t: TimeInterval; let ball: CGPoint; let hoops: [CGRect] }
    private struct Sighting { let t: TimeInterval; let ball: CGPoint; let hoop: CGRect }
    private struct Up { let t: TimeInterval; let hoop: CGRect; let shooter: Int? }
    private struct Pending { let event: ShotEvent; let hoop: CGRect; let deadline: TimeInterval; let upT: TimeInterval }

    /// Ball sightings of the last `arcWindow` seconds.
    private var samples: [Sample] = []
    private var up: Up?
    private var lastAbove: Sighting?
    private var pending: Pending?
    private var lastEventT = -TimeInterval.infinity
    private var lastHolder: Int?
    private var lastHolderT = -TimeInterval.infinity
    /// Time of the "up" sighting of the attempt `push` returned last.
    private(set) var lastUpT: TimeInterval?

    init() {}

    /// `holder` is the current possession holder; the detector remembers the last non-nil holder
    /// before the "up" sighting as the shooter.
    mutating func push(_ f: GameFrame, holder: Int?) -> ShotEvent? {
        if let holder {
            lastHolder = holder
            lastHolderT = f.t
        }
        // At most one event per frame: a pending verdict and an open "up" never coexist (cooldown).
        var out: ShotEvent?
        if let p = pending, f.t > p.deadline {
            pending = nil
            out = emit(p.event, upT: p.upT)
        }
        if let la = lastAbove, up != nil, f.t - la.t > Self.vanishWindow {
            out = vanished(now: f.t) ?? out
        }
        guard let ballBox = f.ball else { return out }
        let ball = CGPoint(x: ballBox.midX, y: ballBox.midY)
        samples.append(Sample(t: f.t, ball: ball, hoops: f.hoops))
        samples.removeAll { f.t - $0.t > Self.arcWindow }

        if let p = pending {
            let h = Self.match(f.hoops, to: p.hoop) ?? p.hoop
            if Self.inNet(ball, h) {
                pending = nil
                let e = p.event
                return emit(ShotEvent(t: e.t, made: true, hoop: e.hoop, shooter: e.shooter), upT: p.upT)
            }
        }
        guard !f.hoops.isEmpty else { return out }

        if let u = up, Self.match(f.hoops, to: u.hoop) == nil || f.t - u.t > Self.attemptWindow {
            up = nil
            lastAbove = nil
        }
        guard let u = up else {
            guard f.t - lastEventT >= Self.cooldown else { return out }
            let hoop = f.hoops.min { Self.dist(Self.mid($0), ball) < Self.dist(Self.mid($1), ball) }!
            if Self.inUpZone(ball, hoop), arcOK(hoop) {
                let shooter = f.t - lastHolderT <= Self.shooterLookback ? lastHolder : nil
                up = Up(t: f.t, hoop: hoop, shooter: shooter)
                lastAbove = Sighting(t: f.t, ball: ball, hoop: hoop)
            }
            return out
        }
        let hoop = Self.match(f.hoops, to: u.hoop)!
        if ball.y > hoop.maxY {
            lastAbove = Sighting(t: f.t, ball: ball, hoop: hoop)
            return out
        }
        // "down": below the rim after "up" -> attempt
        let rim = lastAbove ?? Sighting(t: u.t, ball: ball, hoop: u.hoop)
        up = nil
        lastAbove = nil
        lastEventT = f.t
        let made = Self.crossesRim(above: Self.rel(rim.ball, rim.hoop), below: Self.rel(ball, hoop), width: rim.hoop.width)
            || Self.inNet(ball, hoop)
        let event = ShotEvent(t: rim.t, made: made, hoop: rim.hoop, shooter: u.shooter)
        if made { return emit(event, upT: u.t) }
        pending = Pending(event: event, hoop: rim.hoop, deadline: f.t + Self.madeWindow, upT: u.t)
        return out
    }

    private mutating func emit(_ e: ShotEvent, upT: TimeInterval) -> ShotEvent {
        lastUpT = upT
        return e
    }

    /// The ball has not been seen since `lastAbove`: an attempt (miss) if it was near the rim.
    private mutating func vanished(now: TimeInterval) -> ShotEvent? {
        guard let la = lastAbove, let u = up else { return nil }
        up = nil
        lastAbove = nil
        let h = la.hoop
        let near = abs(la.ball.x - h.midX) <= Self.nearRimWidths * h.width
            && la.ball.y - h.maxY <= Self.nearRimHeights * h.height
        guard near else { return nil }
        lastEventT = now
        return emit(ShotEvent(t: la.t, made: false, hoop: h, shooter: u.shooter), upT: u.t)
    }

    /// The ball moved (not a wall fixture) and rose over the last `arcWindow`, hoop-relative.
    private func arcOK(_ hoop: CGRect) -> Bool {
        let rel = samples.compactMap { s in Self.match(s.hoops, to: hoop).map { Self.rel(s.ball, $0) } }
        guard rel.count >= 2 else { return false }
        let xs = rel.map(\.x), ys = rel.map(\.y)
        let yRange = ys.max()! - ys.min()!
        guard hypot(xs.max()! - xs.min()!, yRange) >= Self.minMoveWidths * hoop.width else { return false }
        if rel.count < Self.arcMinSamples { return true }
        return yRange >= Self.arcMinRise * hoop.height
    }

    // MARK: hoop geometry (Vision space, rim line = top of the hoop box)

    /// Ball relative to the hoop's top-left corner: y > 0 above the rim.
    static func rel(_ p: CGPoint, _ h: CGRect) -> CGPoint { CGPoint(x: p.x - h.minX, y: p.y - h.maxY) }

    static func inUpZone(_ b: CGPoint, _ h: CGRect) -> Bool {
        abs(b.x - h.midX) <= zoneWidth * h.width / 2 && b.y > h.maxY && b.y <= h.maxY + zoneAbove * h.height
    }

    static func inNet(_ b: CGPoint, _ h: CGRect) -> Bool {
        let depth = h.maxY - b.y
        return b.x >= h.minX && b.x <= h.maxX && depth > netDepth.lowerBound * h.height
            && depth <= netDepth.upperBound * h.height
    }

    /// Does the line above -> below (hoop-relative) cross the rim line inside the central `rimInner`?
    static func crossesRim(above a: CGPoint, below b: CGPoint, width w: CGFloat) -> Bool {
        let dy = a.y - b.y
        guard dy > 0 else { return false }
        let x = a.x + (b.x - a.x) * (a.y / dy)
        return abs(x - w / 2) <= rimInner * w / 2
    }

    /// The hoop in `hoops` nearest `ref`'s centre, within `hoopMatchWidths` of its width.
    static func match(_ hoops: [CGRect], to ref: CGRect) -> CGRect? {
        guard let best = hoops.min(by: { dist(Self.mid($0), Self.mid(ref)) < dist(Self.mid($1), Self.mid(ref)) }) else { return nil }
        return dist(Self.mid(best), Self.mid(ref)) <= hoopMatchWidths * max(ref.width, 0.02) ? best : nil
    }

    static func dist(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }
    static func mid(_ r: CGRect) -> CGPoint { CGPoint(x: r.midX, y: r.midY) }
}
