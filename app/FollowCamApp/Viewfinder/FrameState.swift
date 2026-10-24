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
    var fit = false

    var body: some View {
        TrackOverlay(tracks: model.visible, frameSize: model.frameSize, lockedID: lockedID,
                     numbers: numbers, trail: model.trail, fit: fit)
    }
}

/// Pan ruler, observing only the pan controller (it publishes on every angle change).
struct PanHUD: View {
    @ObservedObject var pan: PanController

    var body: some View {
        if pan.connected {
            PanScale(angle: pan.angle)
                .frame(height: 44)
                .glassEffect(.regular, in: .rect(cornerRadius: 16))
                .padding(.horizontal, 16)
                .transition(.opacity)
        }
    }
}

struct RigPill: View {
    @ObservedObject var pan: PanController
    let action: () -> Void

    var body: some View {
        if pan.connected {
            GlassPill(label: "RIG", on: true, color: Theme.servo, action: action)
        }
    }
}

struct LevelHUD: View {
    @ObservedObject var level: MotionLevel
    @ObservedObject var pan: PanController

    var body: some View {
        if pan.connected {
            LevelLine(roll: level.rollDegrees, isLevel: level.isLevel)
                .frame(height: 10)
        }
    }
}

/// RECORD / MULTI-CAM / LIVE, locked while anything is rolling or a multi-cam session is open.
struct ModeBar: View {
    @ObservedObject var session: SessionCoordinator
    @Binding var mode: CaptureMode
    let busy: Bool

    var body: some View {
        ModeSwitcher(mode: $mode, locked: busy || session.role != .idle)
    }
}

/// The multi-cam part of the bottom bar: host/join, and the shutter that starts every phone.
struct MultiCamBottom: View {
    @ObservedObject var session: SessionCoordinator
    @ObservedObject var camera: CameraManager
    let name: String

    var body: some View {
        MultiCamControls(session: session, name: name)
        if session.role == .hosting {
            ShutterButton(isRecording: camera.isRecording) {
                if camera.isRecording { session.stopRecording() } else { session.startRecording() }
            }
        } else if case .joined = session.role {
            Text(camera.isRecording ? "Recording. The host starts and stops" : "Waiting for the host to record")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.muted)
                .frame(height: 92)
        }
    }
}

/// Zoom like the Camera app: .5 / 1 / 2 circles centred above the modes. The active circle is the
/// highest preset at or below the current zoom and shows the live value ("1.4×") while pinching;
/// a tap glides to a preset; dragging sideways across the circles zooms continuously, like the
/// Camera app's dial.
struct ZoomControl: View {
    let camera: CameraManager
    @ObservedObject var state: ZoomState
    @State private var dragStart: CGFloat?

    private var presets: [CGFloat] {
        (state.hasUltraWide ? [0.5, 1, 2] : [1, 2]).filter { state.range.contains($0) }
    }

    private var active: CGFloat {
        presets.last(where: { $0 <= state.zoom + 0.01 }) ?? presets.first ?? 1
    }

    static func label(_ z: CGFloat) -> String {
        if z < 1 { return String(format: ".%d", Int((z * 10).rounded())) }
        return abs(z - z.rounded()) < 0.05 ? "\(Int(z.rounded()))" : String(format: "%.1f", z)
    }

    var body: some View {
        GlassEffectContainer(spacing: 2) {
            HStack(spacing: 2) {
                ForEach(presets, id: \.self) { z in
                    let on = z == active
                    Button {
                        camera.setZoom(z, ramp: true)
                    } label: {
                        Text(on ? Self.label(state.zoom) + "×" : Self.label(z))
                            .font(.system(size: on ? 13 : 11, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(on ? Theme.accent : .white)
                            .frame(width: on ? 42 : 34, height: on ? 42 : 34)
                            .background(Circle().fill(.black.opacity(on ? 0.45 : 0.3)))
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .frame(width: 44, height: 44)
                }
            }
            .padding(3)
            .glassEffect(.regular.interactive(), in: .capsule)
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 10)
                .onChanged { v in
                    let start = dragStart ?? state.zoom
                    if dragStart == nil { dragStart = start }
                    camera.setZoom(start * exp(-v.translation.width / 140))
                }
                .onEnded { _ in dragStart = nil }
        )
        .animation(.snappy(duration: 0.2), value: active)
        .sensoryFeedback(.selection, trigger: active)
    }
}
