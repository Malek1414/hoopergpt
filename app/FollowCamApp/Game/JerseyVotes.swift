import Foundation

/// Jersey-number votes per track (port of vision/numbers/read.py `vote`). Reads of 1-2 digits with
/// confidence >= `minConfidence` count; the vote mass of a number is the sum of its confidences. A
/// one-digit read that is part of a two-digit read of the same track (5 on a 55 shirt) is half a vote
/// for the two-digit number. A number is settled with >= `minReads` reads and >= `winShare` of the
/// track's vote mass.
struct JerseyVotes {
    static let minConfidence: Float = 0.4
    static let minReads = 2
    static let winShare: Float = 0.6
    static let maxReads = 12

    private var mass: [Int: [Int: Float]] = [:]
    private var count: [Int: [Int: Int]] = [:]
    private var attempts: [Int: Int] = [:]

    init() {}

    /// One OCR pass over a track's torso (counts towards `maxReads` even when nothing was read).
    mutating func add(track: Int, reads: [(text: String, confidence: Float)]) {
        attempts[track, default: 0] += 1
        for r in reads {
            let s = r.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard (1...2).contains(s.count), s.allSatisfy({ ("0"..."9").contains($0) }),
                  r.confidence >= Self.minConfidence, let n = Int(s) else { continue }
            mass[track, default: [:]][n, default: 0] += r.confidence
            count[track, default: [:]][n, default: 0] += 1
        }
    }

    func number(for track: Int) -> Int? {
        guard var m = mass[track], var c = count[track] else { return nil }
        for d in m.keys where d < 10 {
            let hosts = m.keys.filter { $0 >= 10 && String($0).contains(String(d)) }
            guard let host = hosts.max(by: { m[$0]! < m[$1]! }) else { continue }
            m[host]! += 0.5 * m.removeValue(forKey: d)!
            c[host]! += c.removeValue(forKey: d)!
        }
        let total = m.values.reduce(0, +)
        guard total > 0, let (winner, w) = m.max(by: { $0.value < $1.value }) else { return nil }
        return c[winner]! >= Self.minReads && w / total >= Self.winShare - 1e-6 ? winner : nil
    }

    /// True until a number is settled, and at most `maxReads` reads per track.
    func needsRead(_ track: Int) -> Bool {
        number(for: track) == nil && attempts[track, default: 0] < Self.maxReads
    }
}
