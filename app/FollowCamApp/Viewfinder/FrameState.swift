import CoreGraphics
import SwiftUI

/// What changes every frame and is drawn: only the overlay observes it, so the HUD, buttons and
/// sheets do not re-render thirty times a second (that made the controls feel laggy).
final class FrameModel: ObservableObject {
    @Published var visible: [Track] = []
    @Published var trail: [CGPoint] = []
    @Published var frameSize = CGSize(width: 1080, height: 1920)
}

/// Per-frame bookkeeping that is never drawn directly. A plain class held in @State: mutating it
/// does not re-render anything.
final class FrameState {
    var book = TrackBook()
    var visible: [Track] = []
    var frameSize = CGSize(width: 1080, height: 1920)
    var ballTrail: [ContentView.TrailPoint] = []
    var lockLastCenter: CGPoint?
    var lockLostAt: TimeInterval?
    var follow = AutoFollow()
    var frameCount = 0
    var recFrames = 0
    var recTargetFrames = 0
    var recHRRange: ClosedRange<Int>?
    var recSwept: ClosedRange<Double> = 90...90
    var stats = GameStats()
    var votes = JerseyVotes()
    var lastJerseyRead: TimeInterval = 0
    var lastSightingAt: TimeInterval = 0
    var lastThumbnailAt: TimeInterval = 0
    var lastInferPublish: TimeInterval = 0
}

/// The overlay, observing only the per-frame model.
struct TrackOverlayHost: View {
    @ObservedObject var model: FrameModel
    let lockedID: Int?
    let numbers: [Int: Int]

    var body: some View {
        TrackOverlay(tracks: model.visible, frameSize: model.frameSize, lockedID: lockedID,
                     numbers: numbers, trail: model.trail)
    }
}

/// Pan ruler, observing only the pan controller (it publishes on every angle change).
struct PanHUD: View {
    @ObservedObject var pan: PanController

    var body: some View {
        PanScale(angle: pan.angle)
            .frame(height: 44)
            .glassEffect(.regular, in: .rect(cornerRadius: 16))
            .padding(.horizontal, 16)
    }
}

struct WedgeHUD: View {
    @ObservedObject var pan: PanController
    let swept: ClosedRange<Double>

    var body: some View {
        CoverageWedge(angle: pan.angle, swept: swept)
            .frame(width: 92, height: 58)
            .padding(6)
            .glassEffect(.regular, in: .rect(cornerRadius: 14))
    }
}

struct RigPill: View {
    @ObservedObject var pan: PanController
    let host: String

    var body: some View {
        GlassPill(label: "RIG", on: pan.connected, color: Theme.servo) { pan.connect(host: host) }
    }
}

struct LevelHUD: View {
    @ObservedObject var level: MotionLevel

    var body: some View {
        LevelLine(roll: level.rollDegrees, isLevel: level.isLevel)
            .frame(height: 10)
    }
}

/// 0.5x / 1x / 2x presets on glass; the selected one shows the live value while pinching.
struct ZoomControl: View {
    @ObservedObject var camera: CameraManager

    private var presets: [CGFloat] {
        (camera.hasUltraWide ? [0.5, 1, 2] : [1, 2, 4]).filter { camera.zoomRange.contains($0) }
    }

    private func label(_ z: CGFloat) -> String {
        z < 1 ? ".5" : (z == z.rounded() ? "\(Int(z))" : String(format: "%.1f", z))
    }

    var body: some View {
        let current = presets.min(by: { abs($0 - camera.zoom) < abs($1 - camera.zoom) })
        GlassEffectContainer(spacing: 4) {
            HStack(spacing: 4) {
                ForEach(presets, id: \.self) { z in
                    let on = z == current
                    Button {
                        camera.setZoom(z, ramp: true)
                    } label: {
                        Text(on ? label(camera.zoom) + "×" : label(z))
                            .font(.system(size: on ? 13 : 12, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(on ? Theme.accent : .white)
                            .frame(width: on ? 44 : 34, height: 34)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: .circle)
                }
            }
        }
        .animation(.snappy, value: current)
        .sensoryFeedback(.selection, trigger: current)
    }
}
