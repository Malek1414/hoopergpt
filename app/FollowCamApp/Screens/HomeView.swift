import AVFoundation
import SwiftUI

/// First launch: onboarding. After that: home with the recording options, then the camera.
struct RootView: View {
    @AppStorage("didOnboardV2") private var didOnboard = false
    @AppStorage("preferredMode") private var preferredMode = CaptureMode.record.rawValue
    @State private var cameraMode: CaptureMode?

    var body: some View {
        Group {
            if let mode = cameraMode {
                ContentView(initialMode: mode) { cameraMode = nil }
                    .transition(.opacity)
            } else if !didOnboard {
                OnboardingView { mode in
                    preferredMode = mode.rawValue
                    didOnboard = true
                    cameraMode = mode
                }
                .transition(.opacity)
            } else {
                HomeView { cameraMode = $0 }
                    .transition(.opacity)
            }
        }
        .onAppear {
            // `-openCamera record|multicam|live` (launch argument) opens the camera directly: screenshots, demos.
            if let raw = UserDefaults.standard.string(forKey: "openCamera"), let m = CaptureMode(rawValue: raw.uppercased()) ?? (raw == "multicam" ? .multicam : nil) {
                cameraMode = m
            }
        }
        .animation(.smooth, value: cameraMode)
        .animation(.smooth, value: didOnboard)
        .preferredColorScheme(.dark)
    }
}

private struct Backdrop: View {
    var body: some View {
        ZStack {
            Color.black
            RadialGradient(colors: [Theme.accent.opacity(0.35), .clear], center: .topTrailing,
                           startRadius: 20, endRadius: 520)
            RadialGradient(colors: [Theme.servo.opacity(0.18), .clear], center: .bottomLeading,
                           startRadius: 10, endRadius: 420)
            CourtLines().stroke(.white.opacity(0.06), lineWidth: 1.5)
        }
        .ignoresSafeArea()
    }
}

/// Half-court markings, drawn faintly behind the home and onboarding screens.
private struct CourtLines: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let cx = r.midX, top = r.minY + r.height * 0.06
        let w = r.width * 0.9
        p.addRect(CGRect(x: cx - w / 2, y: top, width: w, height: r.height * 0.88))
        let key = CGRect(x: cx - r.width * 0.2, y: top, width: r.width * 0.4, height: r.height * 0.3)
        p.addRect(key)
        p.addEllipse(in: CGRect(x: cx - r.width * 0.15, y: key.maxY - r.width * 0.15, width: r.width * 0.3, height: r.width * 0.3))
        p.addArc(center: CGPoint(x: cx, y: top + r.height * 0.06), radius: r.width * 0.42,
                 startAngle: .degrees(10), endAngle: .degrees(170), clockwise: false)
        p.addEllipse(in: CGRect(x: cx - 14, y: top + r.height * 0.04, width: 28, height: 28))
        return p
    }
}

struct HomeView: View {
    let open: (CaptureMode) -> Void

    var body: some View {
        ZStack {
            Backdrop()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("HooperGPT")
                            .font(.system(size: 40, weight: .heavy, design: .rounded))
                        Text("Films the game, follows the ball, keeps the score.")
                            .font(.system(size: 16, weight: .medium, design: .rounded))
                            .foregroundStyle(Theme.muted)
                    }
                    .padding(.top, 24)

                    Button { open(.record) } label: {
                        OptionCard(icon: "record.circle", title: "Record a game",
                                   detail: "Auto-follow the ball, boxes on every player, live score.", big: true)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.tint(Theme.accent.opacity(0.45)).interactive(), in: .rect(cornerRadius: 28))

                    HStack(spacing: 14) {
                        Button { open(.multicam) } label: {
                            OptionCard(icon: "square.grid.2x2", title: "Multi-cam",
                                       detail: "Phones pair over Bluetooth. Every angle, one game.")
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
                        Button { open(.live) } label: {
                            OptionCard(icon: "dot.radiowaves.left.and.right", title: "Go live",
                                       detail: "YouTube or Twitch. Viewers get the clean picture.")
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.tint(Theme.rec.opacity(0.35)).interactive(), in: .rect(cornerRadius: 24))
                    }

                    HStack(spacing: 12) {
                        Image(systemName: "cpu").font(.title3).foregroundStyle(Theme.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("On-device detector · round 4").font(.system(.subheadline, design: .rounded).weight(.semibold))
                            Text(String(format: "%.1f%% mAP50 · ball precision %.1f%% · player recall %.1f%%",
                                        ModelCard.map50 * 100, ModelCard.classes[1].precision * 100,
                                        ModelCard.classes[0].recall * 100))
                                .font(.caption.monospacedDigit()).foregroundStyle(Theme.muted)
                        }
                        Spacer()
                    }
                    .padding(16)
                    .glassEffect(.regular, in: .rect(cornerRadius: 20))

                    Text("Clips save to Photos. Video never leaves the phone unless you go live.")
                        .font(.footnote).foregroundStyle(Theme.muted)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
        }
    }
}

private struct OptionCard: View {
    let icon: String
    let title: String
    let detail: String
    var big = false

    var body: some View {
        VStack(alignment: .leading, spacing: big ? 14 : 10) {
            Image(systemName: icon)
                .font(.system(size: big ? 34 : 26, weight: .semibold))
                .foregroundStyle(.white)
            Spacer(minLength: 0)
            Text(title)
                .font(.system(size: big ? 26 : 19, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text(detail)
                .font(.system(size: big ? 15 : 13, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.75))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: big ? 190 : 170, alignment: .leading)
        .padding(big ? 22 : 18)
        .contentShape(Rectangle())
    }
}

struct OnboardingView: View {
    let finish: (CaptureMode) -> Void
    @State private var page = 0

    var body: some View {
        ZStack {
            Backdrop()
            VStack(spacing: 24) {
                TabView(selection: $page) {
                    pageView(icon: "basketball.fill", title: "Your phone is the camera crew",
                             body: "HooperGPT films the game, follows the ball on its own and keeps the score. Put the phone on a tripod, or in the FollowCam rig to pan with the play.")
                        .tag(0)
                    pageView(icon: "viewfinder", title: "Every player, tracked",
                             body: "Brackets stay on each player with a steady ID, jersey numbers are read on the fly, and the ball gets a ring. It all runs on the phone: \(String(format: "%.1f%%", ModelCard.map50 * 100)) mAP50 on 221 test images it never trained on.")
                        .tag(1)
                    choose.tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .always))

                if page < 2 {
                    Button {
                        withAnimation(.snappy) { page += 1 }
                    } label: {
                        Text("Continue")
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(Theme.accent)
                    .padding(.horizontal, 24)
                }
            }
            .padding(.vertical, 30)
        }
    }

    private func pageView(icon: String, title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Image(systemName: icon)
                .font(.system(size: 56, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 104, height: 104)
                .glassEffect(.regular, in: .rect(cornerRadius: 30))
            Text(title)
                .font(.system(size: 34, weight: .heavy, design: .rounded))
            Text(body)
                .font(.system(size: 17, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.75))
            Spacer()
            Spacer()
        }
        .padding(.horizontal, 28)
    }

    private var choose: some View {
        VStack(alignment: .leading, spacing: 14) {
            Spacer()
            Text("How will you film?")
                .font(.system(size: 32, weight: .heavy, design: .rounded))
            Text("You can switch any time from the camera.")
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.muted)
            choice("iphone", "One phone", "On a tripod, auto-follow and score.", .record)
            choice("scope", "FollowCam rig", "The pod pans the phone with the ball.", .record)
            choice("square.grid.2x2", "Multi-cam", "Two or more phones, one game, every angle.", .multicam)
            choice("dot.radiowaves.left.and.right", "Go live", "Stream to YouTube or Twitch.", .live)
            Spacer()
        }
        .padding(.horizontal, 24)
    }

    private func choice(_ icon: String, _ title: String, _ detail: String, _ mode: CaptureMode) -> some View {
        Button {
            AVCaptureDevice.requestAccess(for: .video) { _ in
                DispatchQueue.main.async { finish(mode) }
            }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.title2).foregroundStyle(Theme.accent).frame(width: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 17, weight: .bold, design: .rounded)).foregroundStyle(.white)
                    Text(detail).font(.system(size: 13, weight: .medium, design: .rounded)).foregroundStyle(Theme.muted)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Theme.muted)
            }
            .padding(16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 20))
    }
}
