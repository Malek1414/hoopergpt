import CoreGraphics
import Foundation

/// Gives every detected object a stable ID across frames, so a ring stays on its player instead of
/// sliding to whoever the detector ranked first this frame (detections come back sorted by
/// confidence, and the old overlays were keyed by that order).
///
/// Persons (players and referees) match jointly by overlap, so a player the detector calls a
/// referee for one frame keeps their ID; their class is the majority of the last votes. The ball is
/// small and fast, so it matches by centre distance instead of overlap. Matching is greedy, lowest
/// cost first. IDs are never reused.
struct TrackBook {
    private struct Entry {
        var track: Track
        var playerVotes: [Bool]   // true = player, false = referee; last `voteWindow`
    }

    static let voteWindow = 9
    static let personIoUGate: CGFloat = 0.1
    static let hoopIoUGate: CGFloat = 0.1
    static let ballGate: CGFloat = 0.12
    static let maxPredict: TimeInterval = 0.25

    private var entries: [Entry] = []
    private var nextID = 1

    var tracks: [Track] { entries.map(\.track) }

    static func maxAge(_ cls: HooperClass) -> TimeInterval {
        switch cls {
        case .ball: return 0.5
        case .player, .referee: return 1.0
        case .hoop: return 2.0
        }
    }

    static func isConfirmed(_ t: Track) -> Bool {
        t.cls == .ball ? t.hits >= 1 : t.hits >= 2
    }

    private enum Group { case person, ball, hoop }

    private static func group(_ c: HooperClass) -> Group {
        switch c {
        case .player, .referee: return .person
        case .ball: return .ball
        case .hoop: return .hoop
        }
    }

    /// Match this frame's detections, age out lost tracks, and return the confirmed live ones.
    mutating func update(_ detections: [Detection], at t: TimeInterval) -> [Track] {
        var unmatched = Array(detections.indices)
        var matchedEntries = Set<Int>()

        for group in [Group.person, .ball, .hoop] {
            var pairs: [(cost: CGFloat, entry: Int, det: Int)] = []
            for (ei, e) in entries.enumerated() where Self.group(e.track.cls) == group {
                let dt = max(0, t - e.track.lastSeen)
                let predicted = Self.moved(e.track, by: min(dt, Self.maxPredict))
                for di in unmatched where Self.group(detections[di].cls) == group {
                    let d = detections[di].box
                    switch group {
                    case .person, .hoop:
                        let iou = Self.iou(predicted.box, d)
                        let gate = group == .hoop ? Self.hoopIoUGate : Self.personIoUGate
                        if iou > gate { pairs.append((1 - iou, ei, di)) }
                    case .ball:
                        let speed = hypot(e.track.velocity.dx, e.track.velocity.dy)
                        let dist = hypot(predicted.center.x - d.midX, predicted.center.y - d.midY)
                        if dist < Self.ballGate + speed * CGFloat(dt) { pairs.append((dist, ei, di)) }
                    }
                }
            }
            var usedDets = Set<Int>()
            for p in pairs.sorted(by: { $0.cost < $1.cost })
            where !matchedEntries.contains(p.entry) && !usedDets.contains(p.det) {
                matchedEntries.insert(p.entry)
                usedDets.insert(p.det)
                apply(detections[p.det], to: p.entry, at: t)
            }
            unmatched.removeAll { usedDets.contains($0) }
        }

        for di in unmatched {
            let d = detections[di]
            entries.append(Entry(track: Track(id: nextID, cls: d.cls, box: d.box, velocity: .zero,
                                              confidence: d.confidence, hits: 1, lastSeen: t),
                                 playerVotes: d.cls == .referee ? [false] : [true]))
            nextID += 1
        }
        entries.removeAll { t - $0.track.lastSeen > Self.maxAge($0.track.cls) }
        return entries.map(\.track).filter(Self.isConfirmed)
    }

    /// Confirmed tracks moved along their velocity to `t` (at most `maxPredict` past their last
    /// sighting). Used to draw boxes where the object is now, not where it was when analysed.
    func predicted(at t: TimeInterval) -> [Track] {
        entries.map(\.track).filter(Self.isConfirmed).map {
            Self.moved($0, by: min(max(0, t - $0.lastSeen), Self.maxPredict))
        }
    }

    private mutating func apply(_ d: Detection, to index: Int, at t: TimeInterval) {
        var e = entries[index]
        let dt = t - e.track.lastSeen
        if dt > 0.001 {
            let v = CGVector(dx: (d.box.midX - e.track.center.x) / CGFloat(dt),
                             dy: (d.box.midY - e.track.center.y) / CGFloat(dt))
            e.track.velocity = e.track.hits == 1 && e.track.velocity == .zero
                ? v
                : CGVector(dx: 0.6 * v.dx + 0.4 * e.track.velocity.dx, dy: 0.6 * v.dy + 0.4 * e.track.velocity.dy)
        }
        e.track.box = d.box
        e.track.confidence = d.confidence
        e.track.hits += 1
        e.track.lastSeen = t
        if Self.group(d.cls) == .person {
            e.playerVotes.append(d.cls != .referee)
            if e.playerVotes.count > Self.voteWindow { e.playerVotes.removeFirst() }
            let players = e.playerVotes.filter { $0 }.count
            e.track.cls = players * 2 >= e.playerVotes.count ? .player : .referee
        }
        entries[index] = e
    }

    private static func moved(_ t: Track, by dt: TimeInterval) -> Track {
        guard dt > 0, t.cls != .hoop else { return t }
        var m = t
        m.box = t.box.offsetBy(dx: t.velocity.dx * CGFloat(dt), dy: t.velocity.dy * CGFloat(dt))
        return m
    }

    static func iou(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let i = a.intersection(b)
        guard !i.isNull, i.width > 0, i.height > 0 else { return 0 }
        let inter = i.width * i.height
        return inter / (a.width * a.height + b.width * b.height - inter)
    }
}
