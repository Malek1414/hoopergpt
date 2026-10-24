import Foundation

/// One NTP-style round trip, all in milliseconds: `t0` local send, `t1` host receive, `t2` host
/// send, `t3` local receive.
struct ClockSample: Equatable {
    let t0, t1, t2, t3: Double

    /// Host clock minus local clock, assuming the two legs took equally long.
    var offset: Double { ((t1 - t0) + (t2 - t3)) / 2 }
    /// Time on the wire, without the host's turnaround.
    var rtt: Double { (t3 - t0) - (t2 - t1) }
}

/// Estimates the host clock offset from ping/pong round trips. Uses the 5 samples with the lowest
/// round trip (all of them if fewer): a slow round trip is usually a lopsided one, and a lopsided
/// trip skews the offset by half the difference between its legs.
///
/// Only the most recent `capacity` samples are kept, so the 30 s re-syncs follow clock drift
/// instead of being outvoted by old samples.
struct ClockSync {
    static let capacity = 16
    static let best = 5

    private var samples: [ClockSample] = []

    init() {}

    mutating func add(_ s: ClockSample) {
        samples.append(s)
        if samples.count > Self.capacity { samples.removeFirst(samples.count - Self.capacity) }
    }

    var count: Int { samples.count }

    /// Host minus local, in ms: the median offset of the lowest-RTT samples.
    var offsetMs: Double? { Self.median(bestSamples.map(\.offset)) }

    /// Half the median round trip of the same samples, in ms.
    var errorMs: Double? { Self.median(bestSamples.map(\.rtt)).map { $0 / 2 } }

    private var bestSamples: [ClockSample] {
        Array(samples.sorted { $0.rtt < $1.rtt }.prefix(Self.best))
    }

    private static func median(_ xs: [Double]) -> Double? {
        guard !xs.isEmpty else { return nil }
        let s = xs.sorted()
        let m = s.count / 2
        return s.count % 2 == 1 ? s[m] : (s[m - 1] + s[m]) / 2
    }
}
