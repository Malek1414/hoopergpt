import SwiftUI

/// One accent (the printed parts' orange), red only for REC and LIVE, servo blue for the rig.
enum Theme {
    static let accent = Color(red: 0.92, green: 0.39, blue: 0.08)
    static let servo = Color(red: 0.25, green: 0.52, blue: 1.0)
    static let rec = Color(red: 1.0, green: 0.23, blue: 0.19)
    static let muted = Color.white.opacity(0.6)
}

/// A Liquid Glass status pill: lamp, label, optional value. Tappable.
struct GlassPill: View {
    let label: String
    let on: Bool
    let color: Color
    var value: String?
    var pulsing = false
    let action: () -> Void

    private var lamp: some View {
        Circle()
            .fill(on ? color : Color.white.opacity(0.25))
            .frame(width: 7, height: 7)
            .shadow(color: on ? color.opacity(0.8) : .clear, radius: 4)
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                // Only a searching lamp animates; an always-running phase animator on every pill
                // kept the main thread busy for nothing.
                if pulsing {
                    lamp.phaseAnimator([1.0, 0.35]) { c, phase in c.opacity(phase) }
                } else {
                    lamp
                }
                Text(value ?? label)
                    .font(.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(on ? .white : Theme.muted)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
    }
}

/// Camera-idiom shutter on glass: red core morphs to a rounded square while recording.
struct ShutterButton: View {
    let isRecording: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .strokeBorder(.white, lineWidth: 4)
                    .frame(width: 78, height: 78)
                RoundedRectangle(cornerRadius: isRecording ? 8 : 31)
                    .fill(Theme.rec)
                    .frame(width: isRecording ? 32 : 62, height: isRecording ? 32 : 62)
            }
            .frame(width: 92, height: 92)
            .contentShape(Circle())
            .animation(.spring(duration: 0.3, bounce: 0.3), value: isRecording)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
        .accessibilityLabel(isRecording ? "Stop recording" : "Record")
        .sensoryFeedback(.impact(weight: .heavy), trigger: isRecording)
    }
}
