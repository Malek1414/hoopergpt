import CoreGraphics
import Foundation

/// One box-score line: a track, or several tracks with the same known number and team.
struct PlayerLine: Equatable, Identifiable {
    /// "#23" when the number is known, else "P4" (track id). A second line with the same label gets
    /// "~P<smallest track id>" appended so ids stay unique.
    let id: String
    var number: Int?
    var team: Team?
    var trackIDs: Set<Int>
    var pts: Int, reb: Int, ast: Int, fgm: Int, fga: Int
}

enum GameEvent: Equatable {
    /// `team`: the team attacking that hoop (by hoop side and `homeShootsLeft`). `points` 0: no basket.
    case shot(id: UUID, ShotEvent, points: Int, team: Team?)
    case rebound(player: Int, t: TimeInterval)
    case assist(player: Int, t: TimeInterval)
    case manual(id: UUID, team: Team, points: Int)
}

/// Live game stats from analysed frames: possession, shots, score, PTS/REB/AST/FGM-FGA per player.
///
/// - Points 2 per made shot by default; a shot counts as a basket (FGM, PTS, score) while its points
///   are > 0. FGA for every attempt with a known shooter.
/// - Team of a shot: hoop centre x < 0.5 is the left hoop; home attacks the left hoop when
///   `homeShootsLeft`. A shooter without a user-set team inherits the team of the basket they scored.
/// - Rebound: after a miss, the first confirmed new holder within `reboundWindow`.
/// - Assist: on a made shot, the holder before the shooter, if the shooter's possession began within
///   `assistWindow` before the shot's up sighting, no shot happened in between, and the two are not
///   known to be on different teams.
struct GameStats {
    static let defaultPoints = 2
    static let reboundWindow: TimeInterval = 5
    static let assistWindow: TimeInterval = 3

    var homeShootsLeft: Bool
    private(set) var holder: Int?

    private struct Entry {
        var event: GameEvent
        /// The shot an assist or rebound belongs to: it disappears with that shot.
        let shot: UUID?
    }
    private struct Segment { let player: Int?; let start: TimeInterval }

    private var possession = PossessionTracker()
    private var detector = ShotDetector()
    private var log: [Entry] = []
    private var numbers: [Int: Int] = [:]
    private var userTeams: [Int: Team] = [:]
    private var segments: [Segment] = [Segment(player: nil, start: -.infinity)]
    private var reboundFor: (shot: UUID, t: TimeInterval)?
    private var lastShotUpT = -TimeInterval.infinity

    init(homeShootsLeft: Bool = true) {
        self.homeShootsLeft = homeShootsLeft
    }

    /// New events from this frame.
    mutating func push(_ f: GameFrame) -> [GameEvent] {
        var out: [GameEvent] = []
        if let change = possession.push(f) {
            segments.append(Segment(player: change.to, start: change.t))
            if segments.count > 64 { segments.removeFirst(segments.count - 64) }
            if let to = change.to, let r = reboundFor {
                reboundFor = nil
                if change.t - r.t <= Self.reboundWindow {
                    out.append(record(.rebound(player: to, t: change.t), shot: r.shot))
                }
            }
        }
        holder = possession.holder

        guard let shot = detector.push(f, holder: holder) else { return out }
        let upT = detector.lastUpT ?? shot.t
        let id = UUID()
        let team = basketTeam(shot.hoop)
        reboundFor = nil
        out.append(record(.shot(id: id, shot, points: shot.made ? Self.defaultPoints : 0, team: team), shot: nil))
        if shot.made {
            if let passer = assister(shooter: shot.shooter, upT: upT, basket: team) {
                out.append(record(.assist(player: passer, t: shot.t), shot: id))
            }
        } else if let reb = segments.first(where: { $0.start >= shot.t && $0.player != nil }), let p = reb.player {
            out.append(record(.rebound(player: p, t: reb.start), shot: id))  // grabbed before the verdict
        } else {
            reboundFor = (id, shot.t)
        }
        lastShotUpT = upT
        return out
    }

    mutating func setNumber(_ n: Int?, track: Int) {
        numbers[track] = n
    }

    mutating func setTeam(_ team: Team, track: Int) {
        userTeams[track] = team
    }

    mutating func addManual(team: Team, points: Int) {
        _ = record(.manual(id: UUID(), team: team, points: points), shot: nil)
    }

    /// 0 removes the basket's points (still an attempt).
    mutating func setPoints(_ points: Int, shot: UUID) {
        for i in log.indices {
            if case let .shot(id, s, _, team) = log[i].event, id == shot {
                log[i].event = .shot(id: id, s, points: max(0, points), team: team)
            }
        }
    }

    /// Removes the newest manual or shot event (with the assist or rebound that came with a shot).
    mutating func undoLast() {
        guard let i = log.lastIndex(where: {
            switch $0.event {
            case .shot, .manual: return true
            default: return false
            }
        }) else { return }
        let removed = log.remove(at: i)
        if case let .shot(id, _, _, _) = removed.event {
            log.removeAll { $0.shot == id }
            if reboundFor?.shot == id { reboundFor = nil }
        }
    }

    var score: (home: Int, away: Int) {
        var home = 0, away = 0
        for e in log {
            switch e.event {
            case let .shot(_, _, points, team?), let .manual(_, team, points):
                if team == .home { home += points } else { away += points }
            default:
                break
            }
        }
        return (home, away)
    }

    var events: [GameEvent] {
        log.filter(isVisible).map(\.event)
    }

    /// Grouped: tracks with the same known number AND same team merge into one line; otherwise one
    /// line per track. Sorted by pts desc, then id.
    var players: [PlayerLine] {
        var pts: [Int: Int] = [:], reb: [Int: Int] = [:], ast: [Int: Int] = [:]
        var fgm: [Int: Int] = [:], fga: [Int: Int] = [:]
        for e in log where isVisible(e) {
            switch e.event {
            case let .shot(_, s, points, _):
                guard let p = s.shooter else { break }
                fga[p, default: 0] += 1
                if points > 0 {
                    fgm[p, default: 0] += 1
                    pts[p, default: 0] += points
                }
            case let .rebound(p, _):
                reb[p, default: 0] += 1
            case let .assist(p, _):
                ast[p, default: 0] += 1
            case .manual:
                break
            }
        }
        let inferred = inferredTeams()
        var tracks = Set(fga.keys).union(reb.keys).union(ast.keys).union(numbers.keys)
        tracks.formUnion(userTeams.keys)

        struct Key: Hashable { let number: Int; let team: Team }
        var groups: [Key: Set<Int>] = [:]
        var singles: [Int] = []
        for t in tracks {
            if let n = numbers[t], let team = userTeams[t] ?? inferred[t] {
                groups[Key(number: n, team: team), default: []].insert(t)
            } else {
                singles.append(t)
            }
        }
        var lines: [PlayerLine] = []
        func line(_ ids: Set<Int>, number: Int?, team: Team?) -> PlayerLine {
            let sum = { (d: [Int: Int]) in ids.reduce(0) { $0 + d[$1, default: 0] } }
            return PlayerLine(id: number.map { "#\($0)" } ?? "P\(ids.min()!)", number: number, team: team,
                              trackIDs: ids, pts: sum(pts), reb: sum(reb), ast: sum(ast), fgm: sum(fgm), fga: sum(fga))
        }
        for (k, ids) in groups { lines.append(line(ids, number: k.number, team: k.team)) }
        for t in singles { lines.append(line([t], number: numbers[t], team: userTeams[t] ?? inferred[t])) }

        // unique ids: the line with the smallest track id keeps the plain label
        lines.sort { $0.trackIDs.min()! < $1.trackIDs.min()! }
        var seen = Set<String>()
        for i in lines.indices {
            let base = lines[i].id
            if seen.contains(base) {
                let l = lines[i]
                lines[i] = PlayerLine(id: "\(base)~P\(l.trackIDs.min()!)", number: l.number, team: l.team,
                                      trackIDs: l.trackIDs, pts: l.pts, reb: l.reb, ast: l.ast, fgm: l.fgm, fga: l.fga)
            }
            seen.insert(base)
        }
        return lines.sorted { $0.pts != $1.pts ? $0.pts > $1.pts : $0.id < $1.id }
    }

    // MARK: private

    private mutating func record(_ e: GameEvent, shot: UUID?) -> GameEvent {
        log.append(Entry(event: e, shot: shot))
        return e
    }

    private func basketTeam(_ hoop: CGRect) -> Team {
        (hoop.midX < 0.5) == homeShootsLeft ? .home : .away
    }

    /// Assists need their basket to still count; rebounds need their shot to still exist.
    private func isVisible(_ e: Entry) -> Bool {
        guard let id = e.shot else { return true }
        for other in log {
            if case let .shot(sid, _, points, _) = other.event, sid == id {
                if case .assist = e.event { return points > 0 }
                return true
            }
        }
        return false
    }

    /// Team of each shooter from the baskets they scored (latest wins).
    private func inferredTeams() -> [Int: Team] {
        var out: [Int: Team] = [:]
        for e in log {
            if case let .shot(_, s, points, team?) = e.event, points > 0, let p = s.shooter { out[p] = team }
        }
        return out
    }

    private func assister(shooter: Int?, upT: TimeInterval, basket: Team) -> Int? {
        guard let s = shooter,
              let i = segments.lastIndex(where: { $0.player == s && $0.start <= upT }),
              upT - segments[i].start <= Self.assistWindow,
              let j = segments[..<i].lastIndex(where: { $0.player != nil }),
              let passer = segments[j].player,
              passer != s,
              segments[j].start > lastShotUpT else { return nil }
        let shooterTeam = userTeams[s] ?? basket
        if let passerTeam = userTeams[passer] ?? inferredTeams()[passer], passerTeam != shooterTeam { return nil }
        return passer
    }
}
