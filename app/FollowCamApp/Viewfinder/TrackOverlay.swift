import QuartzCore
import SwiftUI

/// Every box, bracket and ring, drawn in one full-screen Canvas from `TrackBook`.
///
/// Full screen on purpose: the camera preview ignores the safe area, and the old overlays did not,
/// so they were squeezed into the safe area and shifted down. Positions go through `ViewMapping`
/// (aspect fill), and each display frame draws the tracks predicted to "now", so boxes keep up with
/// the live picture instead of trailing it by the detector's latency.
struct TrackOverlay: View {
    let book: TrackBook
    let frameSize: CGSize
    let lockedID: Int?
    let numbers: [Int: Int]
    /// Recent ball centres, Vision space, oldest first.
    let trail: [CGPoint]

    /// The preview layer shows a frame about one frame after it was captured.
    static let displayLag: TimeInterval = 1.0 / 30

    var body: some View {
        TimelineView(.animation) { _ in
            Canvas { g, size in
                let map = ViewMapping(imageSize: frameSize, viewSize: size)
                let now = CACurrentMediaTime() - Self.displayLag
                let tracks = book.predicted(at: now)
                for t in tracks where t.cls == .hoop {
                    let r = map.viewRect(fromVision: t.box)
                    g.stroke(Path(roundedRect: r, cornerRadius: 4), with: .color(.white.opacity(0.45)),
                             style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                }
                drawTrail(g, map)
                for t in tracks where t.cls == .player || t.cls == .referee {
                    let r = map.viewRect(fromVision: t.box)
                    let locked = t.id == lockedID
                    let color: Color = locked ? Theme.accent : (t.cls == .referee ? .gray : .white)
                    brackets(g, r, color: color.opacity(locked ? 1 : 0.85), width: locked ? 3 : 1.5)
                    if t.cls == .player {
                        let name = numbers[t.id].map { "#\($0)" } ?? "P\(t.id)"
                        label(g, locked ? "LOCKED · \(name)" : name, at: CGPoint(x: r.minX, y: r.minY - 4),
                              fill: locked ? Theme.accent : .black.opacity(0.55),
                              text: locked ? .black : .white)
                    }
                }
                for t in tracks where t.cls == .ball {
                    let r = map.viewRect(fromVision: t.box)
                    let side = max(r.width, r.height, 12) + 8
                    let ring = CGRect(x: r.midX - side / 2, y: r.midY - side / 2, width: side, height: side)
                    g.stroke(Path(ellipseIn: ring), with: .color(Theme.accent), lineWidth: 2.5)
                    if t.id == lockedID {
                        label(g, "LOCKED · BALL", at: CGPoint(x: ring.minX, y: ring.minY - 4),
                              fill: Theme.accent, text: .black)
                    }
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private func drawTrail(_ g: GraphicsContext, _ map: ViewMapping) {
        guard trail.count > 1 else { return }
        let pts = trail.map { map.viewPoint(fromVision: $0) }
        for i in 1..<pts.count {
            var p = Path()
            p.move(to: pts[i - 1])
            p.addLine(to: pts[i])
            let a = Double(i) / Double(pts.count)
            g.stroke(p, with: .color(Theme.accent.opacity(0.6 * a)), lineWidth: 2 + 2 * a)
        }
    }

    private func brackets(_ g: GraphicsContext, _ r: CGRect, color: Color, width: CGFloat) {
        let arm = max(6, min(r.width, r.height) * 0.22)
        var p = Path()
        for (cx, cy, dx, dy) in [(r.minX, r.minY, 1.0, 1.0), (r.maxX, r.minY, -1.0, 1.0),
                                 (r.minX, r.maxY, 1.0, -1.0), (r.maxX, r.maxY, -1.0, -1.0)] {
            p.move(to: CGPoint(x: cx + dx * arm, y: cy))
            p.addLine(to: CGPoint(x: cx, y: cy))
            p.addLine(to: CGPoint(x: cx, y: cy + dy * arm))
        }
        g.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    private func label(_ g: GraphicsContext, _ s: String, at p: CGPoint, fill: Color, text: Color) {
        let t = g.resolve(Text(s).font(.system(size: 11, weight: .bold, design: .rounded)).foregroundStyle(text))
        let size = t.measure(in: CGSize(width: 240, height: 40))
        let box = CGRect(x: p.x, y: p.y - size.height - 4, width: size.width + 12, height: size.height + 4)
        g.fill(Path(roundedRect: box, cornerRadius: box.height / 2), with: .color(fill))
        g.draw(t, at: CGPoint(x: box.midX, y: box.midY), anchor: .center)
    }
}
