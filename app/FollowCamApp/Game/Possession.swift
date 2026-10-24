import CoreGraphics
import Foundation

/// A confirmed change of ball possession. `to == nil`: loose ball. `t` is when the new state began
/// (the start of the streak that confirmed it, backdated as in vision/stats/possession.py).
struct PossessionChange: Equatable {
    let from: Int?
    let to: Int?
    let t: TimeInterval
}

/// Port of vision/stats/possession.py for one live camera. The candidate holder is the player whose
/// box centre is nearest the ball centre in units of that player's box height, only if within
/// `maxDistHeights`. A new holder must persist `minHold` seconds, a loose ball `minLoose`, before the
/// change is confirmed. Frames without a ball carry the state.
struct PossessionTracker {
    static let maxDistHeights: CGFloat = 1.5
    static let minHold: TimeInterval = 0.2
    static let minLoose: TimeInterval = 0.5

    private(set) var holder: Int?
    /// Candidate that differs from `holder` and since when it has been the candidate.
    private var streak: (candidate: Int?, start: TimeInterval)?

    init() {}

    /// Non-nil only on a confirmed change, reported once.
    mutating func push(_ f: GameFrame) -> PossessionChange? {
        guard let ball = f.ball else { return nil }
        let cand = Self.candidate(ball: CGPoint(x: ball.midX, y: ball.midY), players: f.players)
        if cand == holder {
            streak = nil
            return nil
        }
        if streak == nil || streak?.candidate != cand {
            streak = (cand, f.t)
        }
        let start = streak?.start ?? f.t
        let need = cand == nil ? Self.minLoose : Self.minHold
        guard f.t - start >= need - 1e-6 else { return nil }
        let change = PossessionChange(from: holder, to: cand, t: start)
        holder = cand
        streak = nil
        return change
    }

    static func candidate(ball: CGPoint, players: [Track]) -> Int? {
        var best: Int?
        var bestD = CGFloat.infinity
        for p in players {
            let d = hypot(ball.x - p.box.midX, ball.y - p.box.midY) / max(p.box.height, 1e-6)
            if d < bestD {
                best = p.id
                bestD = d
            }
        }
        return bestD <= maxDistHeights ? best : nil
    }
}
