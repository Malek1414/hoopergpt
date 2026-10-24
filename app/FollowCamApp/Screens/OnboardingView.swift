import AVFoundation
import SwiftUI

/// First launch: two short pages and the "how will you film?" choice.
///
/// Its own pager instead of a page-style TabView: the TabView dragged the glass tile and the
/// backdrop's court lines along the screen edges mid-swipe. Here the backdrop never moves, pages
/// slide and fade inside the same 24 pt margins, and a swipe or the button moves between them.
struct OnboardingView: View {
    /// The chosen mode opens the camera; nil goes to Home (the `-demoAutoplay` walk-through).
    let finish: (CaptureMode?) -> Void
    // `-onboardingPage N` (launch argument) opens on a given page: screenshots.
    @State private var page = min(2, max(0, UserDefaults.standard.integer(forKey: "onboardingPage")))
    @State private var forward = true

    private let pageCount = 3

    var body: some View {
        ZStack {
            OnboardingBackdrop()
            VStack(spacing: 0) {
                topBar
                ZStack {
                    switch page {
                    case 0:
                        IntroPage(hero: AnyView(ViewfinderHero()),
                                  title: "Your phone is the camera crew",
                                  text: "HooperGPT films the game, follows the ball on its own and keeps the score. Put the phone on a tripod, or in the FollowCam rig to pan with the play.")
                            .transition(slide)
                    case 1:
                        IntroPage(hero: AnyView(TrackingHero()),
                                  title: "Every player, tracked",
                                  text: "Each player gets a box that stays with them, jersey numbers are read on the fly and the ball gets a ring. It all runs on the phone: \(String(format: "%.1f%%", ModelCard.map50 * 100)) mAP50 on 221 test images it never trained on.")
                            .transition(slide)
                    default:
                        ChoosePage(choose: choose)
                            .transition(slide)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(swipe)
                if page < pageCount - 1 {
                    Button { go(page + 1) } label: {
                        Text("Continue")
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .frame(height: 30)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.glassProminent)
                    .tint(Theme.accent)
                    .controlSize(.large)
                    .padding(.bottom, 8)
                    .transition(.opacity)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
        .preferredColorScheme(.dark)
        .task {
            // `-demoAutoplay YES` (launch argument): steps through the pages, then Home. For recording the intro.
            guard UserDefaults.standard.bool(forKey: "demoAutoplay") else { return }
            for p in 1..<pageCount {
                try? await Task.sleep(for: .seconds(3.5))
                go(p)
            }
            try? await Task.sleep(for: .seconds(4))
            finish(nil)
        }
    }

    private var slide: AnyTransition {
        .asymmetric(insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                    removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity))
    }

    private var topBar: some View {
        HStack {
            HStack(spacing: 6) {
                ForEach(0..<pageCount, id: \.self) { i in
                    Capsule()
                        .fill(i == page ? Theme.accent : Color.white.opacity(0.25))
                        .frame(width: i == page ? 22 : 7, height: 7)
                }
            }
            .animation(.snappy, value: page)
            Spacer()
            if page < pageCount - 1 {
                Button("Skip") { go(pageCount - 1) }
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.muted)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
        }
        .frame(height: 44)
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 24)
            .onEnded { v in
                guard abs(v.translation.width) > abs(v.translation.height) else { return }
                if v.translation.width < -40, page < pageCount - 1 { go(page + 1) }
                if v.translation.width > 40, page > 0 { go(page - 1) }
            }
    }

    private func go(_ p: Int) {
        forward = p > page
        withAnimation(.spring(duration: 0.45, bounce: 0.12)) { page = p }
    }

    private func choose(_ mode: CaptureMode) {
        AVCaptureDevice.requestAccess(for: .video) { _ in
            DispatchQueue.main.async { finish(mode) }
        }
    }
}

/// Black with two soft glows; nothing near the screen edges.
private struct OnboardingBackdrop: View {
    var body: some View {
        ZStack {
            Color.black
            RadialGradient(colors: [Theme.accent.opacity(0.32), .clear], center: UnitPoint(x: 0.5, y: 0.28),
                           startRadius: 10, endRadius: 360)
            RadialGradient(colors: [Theme.servo.opacity(0.12), .clear], center: .bottom,
                           startRadius: 10, endRadius: 420)
        }
        .ignoresSafeArea()
    }
}

private struct IntroPage: View {
    let hero: AnyView
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 12)
            hero
                .frame(maxWidth: .infinity)
                .frame(height: 300)
            Spacer(minLength: 24)
            Text(title)
                .font(.system(size: 34, weight: .heavy, design: .rounded))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 12)
            Text(text)
                .font(.system(size: 17, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.72))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 28)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Page 1: a viewfinder frame with corner brackets around the ball, its ring pulsing.
private struct ViewfinderHero: View {
    @State private var pulse = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.accent.opacity(0.35), lineWidth: 2)
                .frame(width: 170, height: 170)
                .scaleEffect(pulse ? 1.18 : 0.9)
                .opacity(pulse ? 0 : 1)
            Circle()
                .stroke(Theme.accent, lineWidth: 3)
                .frame(width: 128, height: 128)
                .shadow(color: Theme.accent.opacity(0.6), radius: 16)
            Image(systemName: "basketball.fill")
                .font(.system(size: 78, weight: .semibold))
                .foregroundStyle(Theme.accent)
            CornerBrackets()
                .stroke(.white.opacity(0.9), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .frame(width: 250, height: 250)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.6).repeatForever(autoreverses: false)) { pulse = true }
        }
    }
}

private struct CornerBrackets: Shape {
    func path(in r: CGRect) -> Path {
        let arm = r.width * 0.16
        var p = Path()
        for (cx, cy, dx, dy) in [(r.minX, r.minY, 1.0, 1.0), (r.maxX, r.minY, -1.0, 1.0),
                                 (r.minX, r.maxY, 1.0, -1.0), (r.maxX, r.maxY, -1.0, -1.0)] {
            p.move(to: CGPoint(x: cx + dx * arm, y: cy))
            p.addLine(to: CGPoint(x: cx, y: cy))
            p.addLine(to: CGPoint(x: cx, y: cy + dy * arm))
        }
        return p
    }
}

/// Page 2: what the camera screen looks like — player boxes with their tabs and the ball's ring.
private struct TrackingHero: View {
    @State private var drift = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 28)
                .fill(Color.white.opacity(0.04))
                .overlay(RoundedRectangle(cornerRadius: 28).stroke(.white.opacity(0.1), lineWidth: 1))
            player("#23", locked: true).frame(width: 70, height: 140).offset(x: -78, y: drift ? 14 : 22)
            player("P4", locked: false).frame(width: 62, height: 124).offset(x: 34, y: drift ? 30 : 22)
            player("#7", locked: false).frame(width: 54, height: 108).offset(x: 108, y: drift ? -24 : -30)
            ZStack {
                Circle().stroke(Theme.accent, lineWidth: 2.5).frame(width: 30, height: 30)
                Circle().fill(Theme.accent).frame(width: 14, height: 14)
            }
            // Above the players and clear of their tabs.
            .offset(x: drift ? -6 : 18, y: drift ? -116 : -104)
        }
        .frame(width: 300, height: 280)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) { drift = true }
        }
    }

    private func player(_ label: String, locked: Bool) -> some View {
        let color: Color = locked ? Theme.accent : .white
        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 6)
                .fill(locked ? Theme.accent.opacity(0.14) : .clear)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(color.opacity(0.9), lineWidth: locked ? 3 : 1.6))
            Text(locked ? "LOCKED · \(label)" : label)
                .font(.system(size: 10, weight: .heavy, design: .rounded))
                .foregroundStyle(.black)
                .padding(.horizontal, 5).padding(.vertical, 2)
                .background(color, in: RoundedRectangle(cornerRadius: 4))
                .fixedSize()
                .offset(y: -20)
        }
    }
}

/// Page 3: how will you film.
private struct ChoosePage: View {
    let choose: (CaptureMode) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Spacer(minLength: 8)
            Text("How will you film?")
                .font(.system(size: 34, weight: .heavy, design: .rounded))
            Text("You can switch any time from the camera.")
                .font(.system(size: 17, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.72))
                .padding(.bottom, 10)
            row("iphone", "One phone", "On a tripod: auto-follow and the score.", .record)
            row("scope", "FollowCam rig", "The pod pans the phone with the ball.", .record)
            row("square.grid.2x2", "Multi-cam", "Two or more phones, one game, every angle.", .multicam)
            row("dot.radiowaves.left.and.right", "Go live", "Stream to YouTube or Twitch.", .live)
            Spacer(minLength: 12)
            Label("Camera access is asked next. Video stays on your phone unless you go live.",
                  systemImage: "lock.shield")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.muted)
                .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ icon: String, _ title: String, _ detail: String, _ mode: CaptureMode) -> some View {
        Button { choose(mode) } label: {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 44, height: 44)
                    .background(Theme.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 17, weight: .bold, design: .rounded)).foregroundStyle(.white)
                    Text(detail).font(.system(size: 13, weight: .medium, design: .rounded)).foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 20))
    }
}
