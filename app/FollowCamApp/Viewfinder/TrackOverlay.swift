import SwiftUI

/// Every box and ring, drawn in one full-screen Canvas over `SyncedPreview`.
///
/// Full screen on purpose: the picture ignores the safe area, so the boxes must too. Positions go
/// through `ViewMapping` (aspect fill). The tracks passed in belong to the frame on screen, so a box
/// sits on its player with no prediction; IDs come from `TrackBook`, so a box never jumps to
/// another player.
struct TrackOverlay: View {
    let tracks: [Track]
    let frameSize: CGSize
    let lockedID: Int?
    let numbers: [Int: Int]
    /// Recent ball centres, Vision space, oldest first.
    let trail: [CGPoint]
    /// Aspect fit (video clips) instead of fill (camera).
    var fit = false

    var body: some View {
        Canvas { g, size in
            let map = ViewMapping(imageSize: frameSize, viewSize: size, fit: fit)
            for t in tracks where t.cls == .hoop {
                let r = map.viewRect(fromVision: t.box)
                g.stroke(Path(roundedRect: r, cornerRadius: 4), with: .color(.white.opacity(0.5)),
                         style: StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
            }
            drawTrail(g, map)
            for t in tracks where t.cls == .player || t.cls == .referee {
                let r = map.viewRect(fromVision: t.box)
                let locked = t.id == lockedID
                let color: Color = locked ? Theme.accent : (t.cls == .referee ? Color.gray : Color.white)
                let shape = Path(roundedRect: r, cornerRadius: 6)
                if locked { g.fill(shape, with: .color(Theme.accent.opacity(0.12))) }
                g.stroke(shape, with: .color(color.opacity(locked ? 1 : 0.9)), lineWidth: locked ? 3 : 1.6)
                let name = t.cls == .referee ? "REF" : (numbers[t.id].map { "#\($0)" } ?? "P\(t.id)")
                tab(g, locked ? "LOCKED · \(name)" : name, over: r,
                    fill: locked ? Theme.accent : (t.cls == .referee ? Color.gray : Color.white),
                    text: .black)
            }
            for t in tracks where t.cls == .ball {
                let r = map.viewRect(fromVision: t.box)
                let side = max(r.width, r.height, 12) + 8
                let ring = CGRect(x: r.midX - side / 2, y: r.midY - side / 2, width: side, height: side)
                g.stroke(Path(ellipseIn: ring), with: .color(Theme.accent), lineWidth: 2.5)
                if t.id == lockedID {
                    tab(g, "LOCKED · BALL", over: ring, fill: Theme.accent, text: .black)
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

    /// A label tab sitting on the box's top edge, left aligned, like a broadcast tag.
    private func tab(_ g: GraphicsContext, _ s: String, over r: CGRect, fill: Color, text: Color) {
        let t = g.resolve(Text(s).font(.system(size: 11, weight: .heavy, design: .rounded)).foregroundStyle(text))
        let size = t.measure(in: CGSize(width: 240, height: 40))
        let box = CGRect(x: r.minX, y: r.minY - size.height - 4, width: size.width + 10, height: size.height + 4)
        g.fill(Path(roundedRect: box, cornerRadius: 4), with: .color(fill))
        g.draw(t, at: CGPoint(x: box.midX, y: box.midY), anchor: .center)
    }
}
