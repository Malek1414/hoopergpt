import CoreGraphics
import Foundation

/// How well the phones of one session kept the ball in sight between two host times.
struct CoverageReport: Equatable {
    struct Segment: Equatable {
        let startMs: Double
        let endMs: Double
        let view: UUID
    }

    /// Share of slots in which any view saw the ball, 0...1.
    let combined: Double
    /// Share of slots in which that view saw the ball, 0...1.
    let perView: [UUID: Double]
    /// Longest run of slots in which no view saw the ball, in seconds.
    let longestGapS: Double
    /// Longest run of slots in which that view did not see the ball, in seconds.
    let longestGapPerViewS: [UUID: Double]
    /// Best view over time, adjacent slots with the same view merged. Slots nobody covered have
    /// no segment.
    let timeline: [Segment]
}

/// Host-side fusion of every phone's sightings, in fixed slots of host time. Per view and slot it
/// keeps the highest ball confidence; a slot is covered if any view saw a ball. The best view is
/// the most confident one, with hysteresis: a switch needs the new view to beat the current one
/// by 0.1 for 3 consecutive covered slots, so the best angle does not flap.
struct CoverageFusion {
    static let switchMargin: Float = 0.1
    static let switchSlots = 3
    /// The live answer only commits slots this many behind the newest, so a sighting that arrives
    /// a little late (another phone, network jitter) still counts.
    static let liveLagSlots = 2

    let slotMs: Double
    /// Every view that sent a sighting, in the order they first appeared.
    private(set) var views: [UUID] = []

    private var order: [UUID: Int] = [:]
    /// Covered slots only: slot index -> view -> best ball confidence.
    private var slots: [Int: [UUID: Float]] = [:]
    private var newestSlot: Int?
    private var live = Picker()
    private var settledThrough: Int?
    /// Covered slots after `settledThrough`, not yet fed to `live`.
    private var pending: Set<Int> = []

    init(slotMs: Double = 100) {
        self.slotMs = slotMs
    }

    mutating func add(_ s: Sighting) {
        guard let k = slot(s.hostMs) else { return }
        if order[s.view] == nil {
            order[s.view] = views.count
            views.append(s.view)
        }
        if s.ball != nil {
            let c = s.ballConfidence ?? 0
            slots[k, default: [:]][s.view] = max(slots[k]?[s.view] ?? -.infinity, c)
            if settledThrough.map({ k > $0 }) ?? true { pending.insert(k) }
        }
        if newestSlot.map({ k > $0 }) ?? true { newestSlot = k }
        settle()
    }

    /// Best view in the newest slot, with hysteresis; nil when nobody sees the ball there.
    var liveBestView: UUID? {
        guard let newest = newestSlot, slots[newest] != nil else { return nil }
        var p = live
        var best: UUID?
        for k in pending.sorted() {
            best = p.step(slot: k, confidences: slots[k] ?? [:], order: order)
        }
        return best
    }

    /// Coverage over the slots that overlap [fromMs, toMs).
    func report(fromMs: Double, toMs: Double) -> CoverageReport {
        let zeros = Dictionary(uniqueKeysWithValues: views.map { ($0, 0) })
        guard toMs > fromMs, let first = slot(fromMs), let end = slot(toMs) else {
            return CoverageReport(combined: 0, perView: zeros.mapValues(Double.init), longestGapS: 0,
                                  longestGapPerViewS: zeros.mapValues(Double.init), timeline: [])
        }
        // The slot holding toMs counts only if toMs is past its start.
        let last = Double(end) * slotMs < toMs ? end : end - 1
        guard last >= first else {
            return CoverageReport(combined: 0, perView: zeros.mapValues(Double.init), longestGapS: 0,
                                  longestGapPerViewS: zeros.mapValues(Double.init), timeline: [])
        }

        var covered = 0, run = 0, longest = 0
        var seen = zeros, viewRun = zeros, viewLongest = zeros
        var picker = Picker()
        var timeline: [CoverageReport.Segment] = []

        for k in first...last {
            let c = slots[k] ?? [:]
            if c.isEmpty {
                run += 1
                longest = max(longest, run)
            } else {
                covered += 1
                run = 0
            }
            for v in views {
                if c[v] != nil {
                    seen[v, default: 0] += 1
                    viewRun[v] = 0
                } else {
                    let r = viewRun[v, default: 0] + 1
                    viewRun[v] = r
                    viewLongest[v] = max(viewLongest[v, default: 0], r)
                }
            }
            guard !c.isEmpty, let best = picker.step(slot: k, confidences: c, order: order) else { continue }
            let start = max(Double(k) * slotMs, fromMs)
            let stop = min(Double(k + 1) * slotMs, toMs)
            if let tail = timeline.last, tail.view == best, tail.endMs == start {
                timeline[timeline.count - 1] = .init(startMs: tail.startMs, endMs: stop, view: best)
            } else {
                timeline.append(.init(startMs: start, endMs: stop, view: best))
            }
        }

        let n = Double(last - first + 1)
        return CoverageReport(
            combined: Double(covered) / n,
            perView: seen.mapValues { Double($0) / n },
            longestGapS: Double(longest) * slotMs / 1000,
            longestGapPerViewS: viewLongest.mapValues { Double($0) * slotMs / 1000 },
            timeline: timeline
        )
    }

    private func slot(_ ms: Double) -> Int? {
        let x = (ms / slotMs).rounded(.down)
        guard x.isFinite, abs(x) < 1e15 else { return nil }
        return Int(x)
    }

    private mutating func settle() {
        guard let newest = newestSlot else { return }
        let horizon = newest - Self.liveLagSlots
        let ready = pending.filter { $0 <= horizon }.sorted()
        for k in ready {
            _ = live.step(slot: k, confidences: slots[k] ?? [:], order: order)
        }
        pending.subtract(ready)
        settledThrough = max(settledThrough ?? horizon, horizon)
    }

    /// The hysteresis. Fed covered slots in increasing order; a skipped (uncovered) slot breaks a
    /// challenger's streak.
    private struct Picker {
        var current: UUID?
        var challenger: UUID?
        var streak = 0
        var lastSlot: Int?

        mutating func step(slot k: Int, confidences c: [UUID: Float], order: [UUID: Int]) -> UUID? {
            if let l = lastSlot, k != l + 1 {
                challenger = nil
                streak = 0
            }
            lastSlot = k
            guard let top = Self.top(c, order) else { return current }
            guard let cur = current else {
                current = top
                return top
            }
            let lead = (c[top] ?? 0) - (c[cur] ?? 0)
            if top != cur, lead >= CoverageFusion.switchMargin - 1e-4 {
                if challenger == top { streak += 1 } else { challenger = top; streak = 1 }
                if streak >= CoverageFusion.switchSlots {
                    current = top
                    challenger = nil
                    streak = 0
                }
            } else {
                challenger = nil
                streak = 0
            }
            return current
        }

        /// Highest confidence; a tie goes to the view seen first.
        static func top(_ c: [UUID: Float], _ order: [UUID: Int]) -> UUID? {
            c.min { a, b in
                a.value != b.value ? a.value > b.value : (order[a.key] ?? .max) < (order[b.key] ?? .max)
            }?.key
        }
    }
}
