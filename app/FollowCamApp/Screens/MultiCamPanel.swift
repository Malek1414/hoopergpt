import CoreImage
import QuartzCore
import SwiftUI
import UIKit

/// Host / join controls for a multi-cam game, shown above the shutter in MULTI-CAM mode.
struct MultiCamControls: View {
    @ObservedObject var session: SessionCoordinator
    let name: String

    var body: some View {
        VStack(spacing: 10) {
            switch session.role {
            case .idle:
                HStack(spacing: 10) {
                    Button { session.host(name: name) } label: {
                        Label("Host game", systemImage: "antenna.radiowaves.left.and.right")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .padding(.horizontal, 6).padding(.vertical, 4)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(Theme.accent)
                    Button { session.browse(name: name) } label: {
                        Label("Join game", systemImage: "person.2.wave.2")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .padding(.horizontal, 6).padding(.vertical, 4)
                    }
                    .buttonStyle(.glass)
                }
                if let e = session.lastError {
                    Text(e).font(.caption).foregroundStyle(Theme.muted)
                }
            case .browsing:
                if session.nearbyHosts.isEmpty {
                    Label("Looking for games nearby…", systemImage: "dot.radiowaves.left.and.right")
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .glassEffect(.regular, in: .capsule)
                }
                ForEach(session.nearbyHosts, id: \.self) { host in
                    Button { session.join(host) } label: {
                        Label("Join \(host)", systemImage: "video.badge.plus")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                    }
                    .buttonStyle(.glassProminent)
                    .tint(Theme.accent)
                }
                Button("Cancel") { session.leave() }.buttonStyle(.glass)
            case .hosting:
                HStack(spacing: 8) {
                    Text("Hosting · \(session.peers.filter(\.connected).count) camera(s) joined")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .glassEffect(.regular, in: .capsule)
                    Button("End") { session.leave() }.buttonStyle(.glass)
                }
            case .joined(let host):
                HStack(spacing: 8) {
                    let offset = session.clockOffsetMs.map { _ in "clock synced" } ?? "syncing clock…"
                    Text("Joined \(host) · \(offset)")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .glassEffect(.regular, in: .capsule)
                    Button("Leave") { session.leave() }.buttonStyle(.glass)
                }
            }
        }
    }
}

/// Host only: one tile per joined camera (its latest thumbnail), a dot when it sees the ball, the
/// angle that has the best look at the ball right now, and combined coverage of the last minute.
struct AnglesStrip: View {
    @ObservedObject var session: SessionCoordinator

    var body: some View {
        if session.role == .hosting {
            TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                let now = session.hostNowMs()
                let best = session.fusion.liveBestView
                let report = session.fusion.report(fromMs: now - 60_000, toMs: now)
                VStack(alignment: .trailing, spacing: 6) {
                    if !session.fusion.views.isEmpty {
                        Text("Ball covered \(Int((report.combined * 100).rounded()))%")
                            .font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .glassEffect(.regular.tint(Theme.accent.opacity(0.5)), in: .capsule)
                    }
                    ForEach(session.peers) { peer in
                        tile(peer, best: best, now: now)
                    }
                }
            }
        }
    }

    private func tile(_ peer: SessionCoordinator.Peer, best: UUID?, now: Double) -> some View {
        let seesBall = peer.lastSighting.map { $0.ball != nil && now - $0.hostMs < 500 } ?? false
        let isBest = peer.lastSighting.map { $0.view == best } ?? false
        return ZStack(alignment: .bottomLeading) {
            Group {
                if let data = peer.thumbnail, let img = UIImage(data: data) {
                    Image(uiImage: img).resizable().scaledToFill()
                } else {
                    Color.black.opacity(0.4)
                }
            }
            .frame(width: 86, height: 120)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            HStack(spacing: 4) {
                Circle().fill(seesBall ? Theme.accent : .white.opacity(0.3)).frame(width: 7, height: 7)
                Text(peer.connected ? peer.name : "\(peer.name) (lost)")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .lineLimit(1)
            }
            .padding(5)
        }
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(isBest ? Theme.accent : .white.opacity(0.2),
                                                           lineWidth: isBest ? 2.5 : 1))
    }
}

/// 320 px JPEG thumbnails of the camera frame for the host's angle tiles.
enum Thumbnailer {
    private static let context = CIContext()

    static func jpeg(_ pixelBuffer: CVPixelBuffer, width: CGFloat = 320) -> Data? {
        let image = CIImage(cvPixelBuffer: pixelBuffer)
        let scale = width / max(1, image.extent.width)
        let small = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        return context.jpegRepresentation(of: small, colorSpace: CGColorSpaceCreateDeviceRGB(),
                                          options: [kCGImageDestinationLossyCompressionQuality as CIImageRepresentationOption: 0.5])
    }
}
