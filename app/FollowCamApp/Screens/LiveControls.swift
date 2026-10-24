import CoreGraphics
import Foundation
import SwiftUI

/// The little state the capture and vision queues need from the screen, behind one lock: the score
/// bug for the stream (nil = clean feed) and the next player whose jersey to read.
final class FrameShare {
    private let lock = NSLock()
    private var bug: ScoreBug?
    private var jerseyJob: (id: Int, box: CGRect)?
    private var thumbnailDue = false
    let renderer = ScoreBugRenderer()

    func setBug(_ b: ScoreBug?) { lock.withLock { bug = b } }
    func currentBug() -> ScoreBug? { lock.withLock { bug } }
    func requestThumbnail() { lock.withLock { thumbnailDue = true } }
    func takeThumbnailRequest() -> Bool {
        lock.withLock {
            defer { thumbnailDue = false }
            return thumbnailDue
        }
    }
    func setJerseyJob(id: Int, box: CGRect) { lock.withLock { jerseyJob = (id, box) } }
    func takeJerseyJob() -> (id: Int, box: CGRect)? {
        lock.withLock {
            defer { jerseyJob = nil }
            return jerseyJob
        }
    }
}

enum CaptureMode: String, CaseIterable {
    case record = "RECORD"
    case multicam = "MULTI-CAM"
    case live = "LIVE"
}

/// RECORD / LIVE switcher above the shutter.
struct ModeSwitcher: View {
    @Binding var mode: CaptureMode
    let locked: Bool

    var body: some View {
        GlassEffectContainer(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(CaptureMode.allCases, id: \.self) { m in
                    Button {
                        withAnimation(.snappy) { mode = m }
                    } label: {
                        Text(m.rawValue)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .tracking(1.5)
                            .foregroundStyle(mode == m ? (m == .live ? Theme.rec : Theme.accent) : Theme.muted)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(mode == m ? .regular.interactive() : .identity, in: .capsule)
                }
            }
        }
        .disabled(locked)
        .opacity(locked ? 0.5 : 1)
    }
}

/// GO LIVE / END on glass, with what the stream is doing.
struct LiveButton: View {
    let state: LiveStreamer.State
    let action: () -> Void

    private var title: String {
        switch state {
        case .idle, .failed: return "GO LIVE"
        case .connecting: return "CONNECTING…"
        case .live: return "END LIVE"
        case .reconnecting(let n): return "RECONNECTING \(n)…"
        }
    }

    private var active: Bool {
        if case .idle = state { return false }
        if case .failed = state { return false }
        return true
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Circle().fill(.white).frame(width: 9, height: 9)
                    .opacity(active ? 1 : 0.85)
                Text(title)
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .tracking(1)
            }
            .foregroundStyle(.white)
            .frame(width: 210, height: 64)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.tint(Theme.rec.opacity(active ? 0.9 : 0.6)).interactive(), in: .capsule)
        .sensoryFeedback(.impact(weight: .heavy), trigger: active)
    }
}

/// Top-strip badge while streaming.
struct LiveBadge: View {
    let state: LiveStreamer.State
    let fps: Int

    var body: some View {
        switch state {
        case .live(let since):
            TimelineView(.periodic(from: since, by: 1)) { ctx in
                let s = Int(ctx.date.timeIntervalSince(since))
                Text(String(format: "● LIVE %02d:%02d · %d fps", s / 60, s % 60, fps))
                    .font(.system(size: 13, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .glassEffect(.regular.tint(Theme.rec.opacity(0.8)), in: .capsule)
            }
        case .connecting, .reconnecting:
            Text("Connecting…")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .padding(.horizontal, 12).padding(.vertical, 8)
                .glassEffect(.regular, in: .capsule)
        case .idle, .failed:
            EmptyView()
        }
    }
}

/// Score in a glass capsule; tap for the box score.
struct ScorePill: View {
    let home: Int
    let away: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text("HOME").font(.system(size: 11, weight: .bold, design: .rounded)).foregroundStyle(Theme.muted)
                Text("\(home)  –  \(away)")
                    .font(.system(size: 20, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
                Text("AWAY").font(.system(size: 11, weight: .bold, design: .rounded)).foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
        .animation(.snappy, value: home + away)
    }
}
