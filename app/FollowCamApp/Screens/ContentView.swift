import AVFoundation
import QuartzCore
import SwiftUI

// Camera screen. The picture fills the screen; boxes, brackets and rings are drawn on the same
// full-screen space through `ViewMapping`, from `TrackBook`'s stable IDs. Controls are Liquid Glass.
// Orange = the printed parts' PLA and anything locked; blue = servo; red = REC only.

struct ContentView: View {
    let onHome: () -> Void
    /// A clip playing in place of the camera ("Analyze a video", or a stand-in second camera).
    let videoURL: URL?

    init(initialMode: CaptureMode = .record, videoURL: URL? = nil, onHome: @escaping () -> Void = {}) {
        self.onHome = onHome
        self.videoURL = videoURL
        _mode = State(initialValue: initialMode)
    }

    @StateObject private var camera = CameraManager()
    // Held, not observed: the subviews that draw pan and level observe them (see FrameState.swift).
    @State private var pan = PanController()
    @StateObject private var heart = HeartRateMonitor()
    @StateObject private var whoop = WhoopAuthCoordinator.shared
    @State private var level = MotionLevel()
    @State private var tracker = SubjectTracker()
    @State private var subjectBox: CGRect?
    @State private var players: [CGRect] = []   // Vision person boxes, only without the detector
    // HooperGPT detector: nil when app/Models/HooperDetector.mlpackage was not built in.
    @State private var hooper = HooperVision.load()
    @State private var display = DisplayHandle()
    @State private var fs = FrameState()
    @State private var pinchStart: CGFloat?
    @State private var model = FrameModel()
    @State private var homeScore = 0
    @State private var awayScore = 0
    @State private var lockedID: Int?
    @State private var numbers: [Int: Int] = [:]
    @State private var autoSource: AutoFollow.Source?
    @State private var autoActive = false
    @AppStorage("autoFollow") private var autoFollow = true
    // Remembered between launches: the laptop does not move between court tests.
    @AppStorage("bridgeHost") private var bridgeHost = "192.168.1.10"
    @State private var showSettings = false
    @State private var recordingStarted: Date?
    @State private var lostFlashUntil: Date?
    @State private var sweptRange: ClosedRange<Double> = 90...90
    // auto-reacquire for the Vision-only fallback: retry the last known box for a short window
    @State private var reacquireBox: CGRect?
    @State private var reacquireUntil: Date = .distantPast
    // session summary counters (active while recording)
    @State private var summary: SessionSummary?
    @AppStorage("didOnboard") private var didOnboard = false
    @State private var showGuide = false
    // WHOOP app credentials (reuse the HUSTLR registration: add the redirect
    // URI followcam://whoop-callback to it at developer.whoop.com)
    @State private var whoopClientID = Keychain.get(KeychainKey.whoopClientID)
        ?? "fcdd77dd-47c5-4530-857a-014a480437b0"
    @State private var whoopSecret = ""
    @State private var whoopStatus: String?
    // live stream, game fs.stats, jersey numbers
    @StateObject private var live = LiveStreamer()
    // Held, not observed: it publishes on every sighting; ModeBar, MultiCamBottom and AnglesStrip observe it.
    @State private var multicam = SessionCoordinator()
    @State private var share = FrameShare()
    @State private var mode: CaptureMode
    @State private var toast: Toast?
    @State private var showBoxScore = false
    @State private var streamServer = StreamTarget.youtube
    @State private var streamKey = ""
    @State private var streamSaved = Keychain.get(StreamTarget.keychainKey).flatMap(StreamTarget.init(keychainValue:))
    @AppStorage("scoreOnStream") private var scoreOnStream = false
    /// Show only analysed frames (boxes exactly on their frame). Off by default: the detector takes
    /// 41-69 ms on an iPhone 16, which caps that picture at 10-15 fps; the live picture runs at 30.
    @AppStorage("exactFrames") private var exactFrames = false
    @AppStorage("streamQuality") private var streamQuality = StreamQuality.p720.rawValue

    struct Toast: Equatable {
        let text: String
        let tint: Color
        let until: Date
    }

    struct TrailPoint: Equatable {
        let p: CGPoint
        let t: TimeInterval
    }

    /// How long a lost lock waits for its player to come back before auto-follow takes over.
    static let relockWindow: TimeInterval = 3
    static let relockRadius: CGFloat = 0.3
    static let tapRadius: CGFloat = 0.08
    static let holdDraw: TimeInterval = 0.15
    /// Jersey OCR takes 50-100 ms: on its own queue it never holds up the detector or the picture.
    private static let ocrQueue = DispatchQueue(label: "hooper.ocr", qos: .utility)

    var body: some View {
        ZStack {
            GeometryReader { geo in
                Group {
                    // Live picture at full frame rate by default; "exact frames" shows the analysed
                    // frames, so boxes sit exactly on the picture they were found in.
                    if videoURL != nil || (hooper != nil && exactFrames) {
                        SyncedPreview(handle: display, fit: videoURL != nil)
                    } else {
                        CameraPreview(layer: camera.previewLayer)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { handleTap($0, viewSize: geo.size) }
                .gesture(
                    MagnifyGesture()
                        .onChanged { v in
                            let start = pinchStart ?? camera.zoomState.zoom
                            if pinchStart == nil { pinchStart = start }
                            camera.setZoom(start * v.magnification)
                        }
                        .onEnded { _ in pinchStart = nil }
                )
            }
            .ignoresSafeArea()

            if hooper != nil {
                TrackOverlayHost(model: model, lockedID: lockedID, numbers: numbers, fit: videoURL != nil)
            } else {
                PlayerRings(players: players, locked: subjectBox, frameSize: fs.frameSize)
                if let box = subjectBox {
                    TargetBrackets(box: box, frameSize: fs.frameSize)
                }
            }

            VStack(spacing: 10) {
                statusStrip
                PanHUD(pan: pan)
                LevelHUD(level: level, pan: pan)
                if hooper != nil {
                    ScorePill(home: homeScore, away: awayScore) { showBoxScore = true }
                }
                if let t = toast, t.until > Date() {
                    Text(t.text)
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16).padding(.vertical, 9)
                        .glassEffect(.regular.tint(t.tint.opacity(0.75)), in: .capsule)
                        .transition(.scale.combined(with: .opacity))
                }
                HStack {
                    Spacer()
                    AnglesStrip(session: multicam)
                }
                .padding(.horizontal, 16)
                Spacer()
                HStack(alignment: .bottom) {
                    if let until = lostFlashUntil, until > Date() {
                        Label("Target lost, tap to lock again", systemImage: "scope")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .glassEffect(.regular.tint(Theme.rec.opacity(0.6)), in: .capsule)
                            .transition(.scale.combined(with: .opacity))
                    }

                }
                .padding(.horizontal, 16)
                bottomBar
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showSettings) { settingsSheet }
        .sheet(item: $summary) { s in SummaryCard(summary: s, camera: camera) }
        .sheet(isPresented: $showBoxScore) { GameReportView(stats: statsBinding) }
        .animation(.snappy, value: toast)
        .onChange(of: live.state) { _, state in
            if case .failed(let message) = state {
                show("Stream failed: \(message)", tint: Theme.rec, for: 4)
            }
        }
        .overlay {
            if showGuide {
                SetupGuide(rigLinked: pan.connected,
                           targetSet: lockedID != nil || tracker.isTracking || autoActive,
                           recording: camera.isRecording) {
                    showGuide = false
                    didOnboard = true
                }
            }
        }
        .onAppear {
            let hooper = hooper   // the detector runs on the vision queue; no view state read there
            let share = share
            let live = live
            let display = display
            let fileMode = videoURL != nil
            // Raw frames and sound go to the stream before anything is drawn: viewers get the clean
            // picture, plus the score bug only when it is switched on.
            camera.onSample = { sample, isVideo in
                guard isVideo else { live.appendAudio(sample); return }
                if let bug = share.currentBug(), let pb = CMSampleBufferGetImageBuffer(sample),
                   let drawn = share.renderer.render(bug, onto: pb),
                   let withBug = ScoreBugRenderer.sampleBuffer(sample, replacingImageWith: drawn) {
                    live.appendVideo(withBug)
                } else {
                    live.appendVideo(sample)
                }
            }
            camera.onFrame = { pixelBuffer, pts in
                let size = CGSize(width: CVPixelBufferGetWidth(pixelBuffer), height: CVPixelBufferGetHeight(pixelBuffer))
                if let hooper {
                    let found = hooper.detect(in: pixelBuffer)
                    let ms = hooper.lastMillis
                    let thumb = share.takeThumbnailRequest() ? Thumbnailer.jpeg(pixelBuffer) : nil
                    if let job = share.takeJerseyJob() {
                        Self.ocrQueue.async {
                            let reads = JerseyReader.read(pixelBuffer, box: job.box)
                            DispatchQueue.main.async { handleJersey(reads, track: job.id) }
                        }
                    }
                    DispatchQueue.main.async {
                        if fs.frameSize != size { fs.frameSize = size; model.frameSize = size }
                        if pts - fs.lastInferPublish > 1 { fs.lastInferPublish = pts; Self.perf(ms, pts) }
                        if !fileMode { display.show(pixelBuffer, pts: pts) }   // same run-loop turn as the boxes below
                        if let thumb { multicam.sendThumbnail(thumb) }
                        handleDetections(found, at: pts)
                    }
                } else {
                    // Without the trained detector: Vision's object tracker and generic person boxes.
                    let box = tracker.track(in: pixelBuffer)
                    let detected = tracker.frameIndex % 3 == 0 ? tracker.humans(in: pixelBuffer) : nil
                    DispatchQueue.main.async {
                        if fs.frameSize != size { fs.frameSize = size; model.frameSize = size }
                        if let detected { players = detected }
                        handleFrame(box: box)
                    }
                }
            }
            multicam.deviceName = UIDevice.current.model
            multicam.onRecord = { _, _ in if !camera.isRecording { startRecordingLocal() } }
            multicam.onStop = { if camera.isRecording { stopRecordingLocal() } }
            if let videoURL {
                // Every frame of the clip is shown; boxes come from the detector as with the camera.
                camera.onDisplay = { sample in
                    guard let pb = CMSampleBufferGetImageBuffer(sample) else { return }
                    let pts = CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sample))
                    DispatchQueue.main.async { display.show(pb, pts: pts) }
                }
                camera.startFile(videoURL)
            } else {
                camera.start()
            }
            level.start()
        }
        .task {
            // `-demoBoxScoreAfter N` (launch argument): opens the box score after N s for 6 s. For recordings.
            let after = UserDefaults.standard.double(forKey: "demoBoxScoreAfter")
            guard after > 0 else { return }
            try? await Task.sleep(for: .seconds(after))
            showBoxScore = true
            try? await Task.sleep(for: .seconds(6))
            showBoxScore = false
        }
        .onDisappear {
            live.stop()
            multicam.leave()
            camera.stop()
        }
    }

    // MARK: tap to lock

    private func handleTap(_ location: CGPoint, viewSize: CGSize) {
        let map = ViewMapping(imageSize: fs.frameSize, viewSize: viewSize, fit: videoURL != nil)
        let p = map.visionPoint(fromView: location)
        lostFlashUntil = nil
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        if hooper != nil {
            let candidates = fs.visible.filter { $0.cls == .player || $0.cls == .ball }
            func d(_ t: Track) -> CGFloat { hypot(t.center.x - p.x, t.center.y - p.y) }
            let inside = candidates.filter { $0.box.insetBy(dx: -0.02, dy: -0.02).contains(p) }
            let pool = inside.isEmpty ? candidates.filter { d($0) < Self.tapRadius } : inside
            if let pick = pool.min(by: { d($0) < d($1) }) {
                lockedID = pick.id
                fs.lockLastCenter = pick.center
                fs.lockLostAt = nil
            } else {
                lockedID = nil
            }
            return
        }
        // Vision-only fallback: snap to the person nearest the tap, else a box around the finger.
        let hit = players.min(by: { hypot($0.midX - p.x, $0.midY - p.y) < hypot($1.midX - p.x, $1.midY - p.y) })
        if let hit, hypot(hit.midX - p.x, hit.midY - p.y) < 0.25 {
            tracker.select(roi: hit)
        } else {
            let w = 120 / max(1, viewSize.width), h = 120 / max(1, viewSize.height)
            tracker.select(roi: CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h))
        }
    }

    private func clearLock() {
        lockedID = nil
        fs.lockLostAt = nil
        tracker.clear()
        subjectBox = nil
        lostFlashUntil = nil
        sweptRange = 90...90
        pan.recenter()
    }

    // MARK: per-frame state with the detector (main thread)

    private func handleDetections(_ found: [Detection], at pts: TimeInterval) {
        fs.frameCount += 1
        let tracks = fs.book.update(found, at: pts)
        Self.perfFrames += 1
        fs.visible = tracks.filter { pts - $0.lastSeen <= Self.holdDraw }
        model.visible = fs.visible
        if let ball = tracks.filter({ $0.cls == .ball && $0.lastSeen == pts }).max(by: { $0.confidence < $1.confidence }) {
            fs.ballTrail.append(TrailPoint(p: ball.center, t: pts))
        }
        fs.ballTrail.removeAll { pts - $0.t > 0.4 }
        model.trail = fs.ballTrail.map(\.p)
        let players = tracks.filter { $0.cls == .player }
        let frame = GameFrame(t: pts,
                              ball: tracks.filter { $0.cls == .ball && $0.lastSeen == pts }
                                  .max(by: { $0.confidence < $1.confidence })?.box,
                              players: players,
                              hoops: tracks.filter { $0.cls == .hoop }.map(\.box))
        for e in fs.stats.push(frame) { announce(e) }
        syncScore()
        // Read one jersey every half second: the biggest player seen this frame without a number yet.
        if pts - fs.lastJerseyRead > 0.5,
           let pick = players.filter({ $0.lastSeen == pts && fs.votes.needsRead($0.id) })
               .max(by: { $0.box.height < $1.box.height }) {
            share.setJerseyJob(id: pick.id, box: pick.box)
            fs.lastJerseyRead = pts
        }
        if multicam.role != .idle, camera.isRecording, pts - fs.lastSightingAt >= 0.1 {
            fs.lastSightingAt = pts
            let ball = tracks.filter { $0.cls == .ball && $0.lastSeen == pts }.max(by: { $0.confidence < $1.confidence })
            let hostMs = multicam.hostNowMs() - (CACurrentMediaTime() - pts) * 1000
            multicam.send(Sighting(view: multicam.viewID, hostMs: hostMs, ball: ball?.box,
                                   ballConfidence: ball?.confidence, players: players.count))
        }
        if case .joined = multicam.role, pts - fs.lastThumbnailAt >= 0.5 {
            fs.lastThumbnailAt = pts
            share.requestThumbnail()
        }
        share.setBug(scoreOnStream ? ScoreBug(home: "HOME", away: "AWAY",
                                              homeScore: fs.stats.score.home, awayScore: fs.stats.score.away) : nil)

        var steerX: Double?
        if let id = lockedID {
            if let t = tracks.first(where: { $0.id == id }) {
                steerX = Double(t.center.x)
                fs.lockLastCenter = t.center
                if fs.lockLostAt != nil {   // reacquired
                    fs.lockLostAt = nil
                    lostFlashUntil = nil
                    UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                }
            } else {
                if fs.lockLostAt == nil {
                    fs.lockLostAt = pts
                    lostFlashUntil = Date().addingTimeInterval(2.5)
                    UINotificationFeedbackGenerator().notificationOccurred(.warning)
                }
                // The lock jumps to the nearest new player near where it was lost, for a few seconds.
                if let last = fs.lockLastCenter,
                   let near = tracks.filter({ $0.cls == .player })
                       .min(by: { hypot($0.center.x - last.x, $0.center.y - last.y) < hypot($1.center.x - last.x, $1.center.y - last.y) }),
                   hypot(near.center.x - last.x, near.center.y - last.y) < Self.relockRadius {
                    lockedID = near.id
                    fs.lockLastCenter = near.center
                    fs.lockLostAt = nil
                    lostFlashUntil = nil
                    steerX = Double(near.center.x)
                    UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                } else if let lost = fs.lockLostAt, pts - lost > Self.relockWindow {
                    lockedID = nil
                    fs.lockLostAt = nil
                }
            }
        }
        // Auto-follow steers only while nobody has a target locked; a tap still wins.
        let auto = autoFollow && lockedID == nil
        let target = auto ? fs.follow.update(found, at: pts) : nil
        if target?.source != autoSource { autoSource = target?.source }
        if (target != nil) != autoActive { autoActive = target != nil }
        if let target { steerX = target.x }
        if let steerX { pan.update(centerX: steerX) }
        countFrame(hasTarget: steerX != nil)
    }

    private func countFrame(hasTarget: Bool) {
        if recordingStarted != nil {
            fs.recFrames += 1
            if hasTarget { fs.recTargetFrames += 1 }
            if let bpm = heart.bpm {
                fs.recHRRange = fs.recHRRange.map { min($0.lowerBound, bpm)...max($0.upperBound, bpm) } ?? bpm...bpm
            }
            let swept = min(fs.recSwept.lowerBound, pan.angle)...max(fs.recSwept.upperBound, pan.angle)
            if swept != fs.recSwept { fs.recSwept = swept }
        }
        // Written only when it grows: a state write per frame re-renders the
        // wedge thirty times a second for a range that has not moved.
        let swept = min(sweptRange.lowerBound, pan.angle)...max(sweptRange.upperBound, pan.angle)
        if swept != sweptRange { sweptRange = swept }
    }

    /// One console line a second: detector time and how many analysed frames reached the screen.
    private static var perfFrames = 0
    private static var perfSince: TimeInterval = 0
    private static func perf(_ ms: Double, _ pts: TimeInterval) {
        let fps = perfSince > 0 ? Double(perfFrames) / max(0.001, pts - perfSince) : 0
        print(String(format: "[hooper] detector %.0f ms, shown %.1f fps", ms, fps))
        perfFrames = 0
        perfSince = pts
    }

    private func rigTapped() {
        if pan.connected {
            show("Rig linked at \(bridgeHost)", tint: Theme.servo)
            return
        }
        pan.connect(host: bridgeHost)
        show("Linking the rig at \(bridgeHost)…", tint: Theme.servo)
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
            if !pan.connected {
                show("No rig at \(bridgeHost). Set the laptop's IP in settings", tint: .gray, for: 3.5)
            }
        }
    }

    private func syncScore() {
        let sc = fs.stats.score
        if sc.home != homeScore { homeScore = sc.home }
        if sc.away != awayScore { awayScore = sc.away }
    }

    /// The box score edits the stats in place; the score pill follows.
    private var statsBinding: Binding<GameStats> {
        Binding(get: { fs.stats }, set: { fs.stats = $0; syncScore() })
    }

    private func handleJersey(_ reads: [(text: String, confidence: Float)], track: Int) {
        fs.votes.add(track: track, reads: reads)
        if let n = fs.votes.number(for: track), numbers[track] != n {
            numbers[track] = n
            fs.stats.setNumber(n, track: track)
        }
    }

    private func name(_ track: Int?) -> String {
        guard let track else { return "" }
        return numbers[track].map { " · #\($0)" } ?? " · P\(track)"
    }

    private func announce(_ e: GameEvent) {
        switch e {
        case .shot(_, let shot, let points, let team):
            if shot.made {
                let side = team.map { $0 == .home ? "HOME" : "AWAY" } ?? ""
                show("+\(points) \(side)\(name(shot.shooter))", tint: Theme.accent)
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            } else {
                show("Miss\(name(shot.shooter))", tint: .gray)
            }
        case .rebound(let player, _):
            show("Rebound\(name(player))", tint: Theme.servo)
        case .assist(let player, _):
            show("Assist\(name(player))", tint: Theme.servo)
        case .manual:
            break
        }
    }

    private func show(_ text: String, tint: Color, for seconds: TimeInterval = 2.2) {
        toast = Toast(text: text, tint: tint, until: Date().addingTimeInterval(seconds))
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds + 0.05) {
            if let t = toast, t.until <= Date() { toast = nil }
        }
    }

    private func toggleLive() {
        switch live.state {
        case .idle, .failed:
            guard let target = streamSaved else {
                show("Add your stream key in settings", tint: Theme.rec)
                showSettings = true
                return
            }
            let quality = StreamQuality(rawValue: streamQuality) ?? .p720
            camera.prepareAudio {
                live.start(target, quality: quality, landscape: fs.frameSize.width > fs.frameSize.height)
            }
        default:
            live.stop()
        }
    }

    private var isLive: Bool {
        if case .idle = live.state { return false }
        if case .failed = live.state { return false }
        return true
    }

    // MARK: per-frame state without the detector (main thread)

    private func handleFrame(box: CGRect?) {
        fs.frameCount += 1
        defer { countFrame(hasTarget: subjectBox != nil) }
        guard let box = box else {
            if subjectBox != nil {   // just lost the target
                lostFlashUntil = Date().addingTimeInterval(2.5)
                reacquireBox = subjectBox
                reacquireUntil = Date().addingTimeInterval(3.0)
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
            }
            subjectBox = nil
            // auto-reacquire: prefer the detected player nearest the last known
            // spot; fall back to a widened blind reseed
            if let lost = reacquireBox, Date() < reacquireUntil, fs.frameCount % 10 == 0 {
                let near = players.min(by: {
                    hypot($0.midX - lost.midX, $0.midY - lost.midY) <
                    hypot($1.midX - lost.midX, $1.midY - lost.midY)
                })
                if let near, hypot(near.midX - lost.midX, near.midY - lost.midY) < 0.3 {
                    tracker.select(roi: near)
                } else {
                    tracker.select(roi: lost.insetBy(dx: -lost.width * 0.35, dy: -lost.height * 0.35))
                }
            }
            return
        }
        if subjectBox == nil, reacquireBox != nil {   // reacquired
            reacquireBox = nil
            lostFlashUntil = nil
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        }
        subjectBox = box
        pan.update(centerX: box.midX)
    }

    // MARK: top status strip — glass lamps + timecode

    private var statusStrip: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                Button(action: onHome) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
                .accessibilityLabel("Home")
                .disabled(camera.isRecording || isLive)
                .opacity(camera.isRecording || isLive ? 0.4 : 1)
                RigPill(pan: pan) { rigTapped() }
                // Shown only while a strap is searched for or connected; started from settings.
                if heart.isActive {
                GlassPill(label: "HR", on: heart.bpm != nil || heart.scanning, color: Theme.rec,
                          value: heart.bpm.map { "♥ \($0)" } ?? (heart.scanning ? "HR…" : nil),
                          pulsing: heart.scanning && heart.bpm == nil) {
                    if heart.isActive {
                        heart.stop()
                        show("Heart rate off", tint: .gray)
                    } else {
                        heart.startScan()
                        show("Looking for a heart rate strap…", tint: Theme.rec)
                    }
                }
                }
                if hooper != nil {
                    GlassPill(label: "AUTO", on: autoFollow && autoActive, color: Theme.accent, value: autoLabel) {
                        autoFollow.toggle()
                        show(autoFollow ? "Auto-follow on" : "Auto-follow off", tint: Theme.accent)
                        fs.follow = AutoFollow()
                        autoSource = nil
                        autoActive = false
                    }
                }
                if lockedID != nil || tracker.isTracking {
                    GlassPill(label: "LOCK", on: true, color: Theme.accent, value: "✕ Lock") { clearLock() }
                }
                if videoURL != nil {
                    Label("Video", systemImage: "film")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .glassEffect(.regular.tint(Theme.accent.opacity(0.35)), in: .capsule)
                }
                Spacer(minLength: 0)
                LiveBadge(state: live.state, fps: live.fps)
                if let started = recordingStarted {
                    TimecodeView(since: started)
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .glassEffect(.regular.tint(Theme.rec.opacity(0.35)), in: .capsule)
                }
                Button { showSettings = true } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
                .accessibilityLabel("Settings")
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
    }

    /// What auto-follow is on, and the detector's time per frame.
    private var autoLabel: String {
        guard autoFollow else { return "AUTO OFF" }
        let what: String
        switch autoSource {
        case .ball: what = "BALL"
        case .predicted: what = "BALL~"
        case .handler: what = "HANDLER"
        case .players: what = "PLAY"
        case nil: what = "AUTO"
        }
        return what
    }

    // MARK: bottom bar — mode + shutter

    private var bottomBar: some View {
        VStack(spacing: 14) {
            ZoomControl(camera: camera, state: camera.zoomState)
            ModeBar(session: multicam, mode: $mode, busy: camera.isRecording || isLive)
            if mode == .live {
                LiveButton(state: live.state) { toggleLive() }
                    .frame(height: 92)
            } else if mode == .multicam {
                MultiCamBottom(session: multicam, camera: camera, name: UIDevice.current.name)
            } else {
                recordShutter
            }
        }
        .padding(.bottom, 24)
    }

    private var recordShutter: some View {
        Group {
            ShutterButton(isRecording: camera.isRecording) {
                if camera.isRecording { stopRecordingLocal() } else { startRecordingLocal() }
            }
        }
    }

    private func stopRecordingLocal() {
        camera.stopRecording()
        heart.endLog(stamp: Int(Date().timeIntervalSince1970))
        if let started = recordingStarted {
            summary = SessionSummary(
                duration: Date().timeIntervalSince(started),
                coverageDeg: fs.recSwept.upperBound - fs.recSwept.lowerBound,
                targetHeld: fs.recFrames > 0 ? Double(fs.recTargetFrames) / Double(fs.recFrames) : 0,
                hr: fs.recHRRange)
        }
        recordingStarted = nil
    }

    private func startRecordingLocal() {
        fs.recFrames = 0
        fs.recTargetFrames = 0
        fs.recHRRange = nil
        fs.recSwept = pan.angle...pan.angle
        heart.beginLog()
        camera.startRecording()
        recordingStarted = Date()
    }

    // MARK: settings sheet

    private var settingsSheet: some View {
        NavigationStack {
            Form {
                Section("Detector") {
                    ModelCardView()
                }
                Section {
                    TextField("Server, e.g. \(StreamTarget.youtube)", text: $streamServer)
                        .font(.system(.footnote, design: .monospaced))
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    SecureField("Stream key", text: $streamKey)
                    Button("Save stream destination") {
                        if let t = StreamTarget(server: streamServer, key: streamKey) {
                            Keychain.set(t.keychainValue, for: StreamTarget.keychainKey)
                            streamSaved = t
                            streamKey = ""
                        }
                    }
                    .disabled(StreamTarget(server: streamServer, key: streamKey) == nil)
                    if let saved = streamSaved {
                        Text(saved.masked).font(.system(.footnote, design: .monospaced)).foregroundStyle(.secondary)
                    }
                    Picker("Quality", selection: $streamQuality) {
                        Text("720p").tag(StreamQuality.p720.rawValue)
                        Text("1080p").tag(StreamQuality.p1080.rawValue)
                    }
                    Toggle("Show the score on the stream", isOn: $scoreOnStream)
                } header: {
                    Text("Live stream")
                } footer: {
                    Text("Viewers get the clean camera picture: no boxes, brackets or player labels. YouTube: Studio → Go live → Stream key.")
                }
                Section {
                    Toggle("Exact frames", isOn: $exactFrames)
                } header: {
                    Text("Viewfinder")
                } footer: {
                    Text("Shows only the frames the detector analysed, so every box sits exactly on its player. The picture then runs at the detector's speed (10-15 fps on an iPhone 16) instead of 30 fps.")
                }
                Section("Heart rate") {
                    Button(heart.isActive ? "Stop heart rate" : "Connect a heart rate strap") {
                        if heart.isActive { heart.stop() } else { heart.startScan() }
                    }
                    Text("Any Bluetooth chest strap, or WHOOP with Heart Rate Broadcast on.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("Rig link") {
                    // .URL, not .decimalPad: a hostname ("malek-mbp.local")
                    // could not be typed at all before.
                    TextField("Laptop IP or hostname", text: $bridgeHost)
                        .font(.system(.body, design: .monospaced))
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    Toggle("Invert pan direction", isOn: $pan.invert)
                    Button(pan.connected ? "Reconnect" : "Connect") {
                        pan.connect(host: bridgeHost)
                    }
                    if pan.connected {
                        Button("Disconnect", role: .destructive) { pan.disconnect() }
                    }
                }
                Section("Recording") {
                    Text(camera.hasAudio
                         ? "Sound is recorded with the video."
                         : "Sound is added on the first recording, if the microphone is allowed.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                Section("WHOOP") {
                    TextField("Client ID", text: $whoopClientID)
                        .font(.system(.footnote, design: .monospaced))
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    SecureField("Client secret", text: $whoopSecret)
                        .font(.system(.footnote, design: .monospaced))
                    Button("Save keys") {
                        WhoopClient.configure(clientID: whoopClientID, secret: whoopSecret)
                        whoopSecret = ""
                        whoopStatus = "Keys saved"
                    }
                    .disabled(whoopClientID.isEmpty || whoopSecret.isEmpty)
                    Button(whoop.connected ? "Connected — sync latest workout" : "Connect WHOOP") {
                        Task {
                            do {
                                if !whoop.connected { try await whoop.connect() }
                                let w = try await WhoopClient.shared.exportLatestWorkout()
                                whoopStatus = w.map {
                                    "Synced workout: strain \($0.score?.strain.map { String(format: "%.1f", $0) } ?? "–"), max HR \($0.score?.maxHeartRate.map { String(Int($0)) } ?? "–")"
                                } ?? "Connected — no workout in the last 24h"
                            } catch {
                                whoopStatus = error.localizedDescription
                            }
                        }
                    }
                    if let status = whoopStatus {
                        Text(status)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                }
                Section {
                    Button("Show setup guide") {
                        showSettings = false
                        showGuide = true
                    }
                    Button("Replay intro") {
                        showSettings = false
                        UserDefaults.standard.set(false, forKey: "didOnboardV2")
                        onHome()
                    }
                    .disabled(camera.isRecording || isLive)
                }
            }
            .navigationTitle("HooperGPT")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
    }
}

private extension Color {
    static let pla = Theme.accent
    static let servo = Theme.servo
    static let chrome = Color(white: 0.6)
}

// MARK: - pan scale: graduated 40-140 ruler with live needle

struct PanScale: View {
    let angle: Double

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let pad: CGFloat = 46   // margin lives INSIDE the full-width band so
                                    // the dark chrome reaches the screen corners
            let x: (Double) -> CGFloat = { pad + (w - 2 * pad) * ($0 - 40) / 100 }
            ZStack(alignment: .topLeading) {
                // ticks every 5 deg, tall every 25
                ForEach(Array(stride(from: 40, through: 140, by: 5)), id: \.self) { deg in
                    Rectangle()
                        .fill(Color.chrome.opacity(deg % 25 == 15 ? 0.9 : 0.45))
                        .frame(width: 1, height: deg % 25 == 15 ? 12 : 7)
                        .position(x: x(Double(deg)), y: 8)
                }
                ForEach([40, 90, 140], id: \.self) { deg in
                    Text("\(deg)")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundColor(.chrome)
                        .position(x: x(Double(deg)), y: 26)
                }
                // needle + readout share the same x — no parallax at any angle
                Rectangle()
                    .fill(Color.pla)
                    .frame(width: 2, height: 16)
                    .position(x: x(angle), y: 8)
                Text("\(Int(angle))°")
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundColor(.pla)
                    .position(x: x(angle), y: 38)
            }
            .animation(.linear(duration: 0.08), value: angle)
        }
        .padding(.top, 6)
    }
}

// MARK: - session summary after each recording

struct SessionSummary: Identifiable {
    let id = UUID()
    let duration: TimeInterval
    let coverageDeg: Double     // swept range while recording
    let targetHeld: Double      // 0...1 share of frames with a locked target
    let hr: ClosedRange<Int>?
}

struct SummaryCard: View {
    let summary: SessionSummary
    @ObservedObject var camera: CameraManager

    /// The headline tells the truth about the save, which finishes a moment
    /// after the sheet appears: saving, saved, or why not.
    private var headline: (String, Color) {
        switch camera.saveState {
        case .idle, .saving: return ("SAVING TO PHOTOS…", .chrome)
        case .saved: return ("SESSION SAVED TO PHOTOS", .white)
        case .failed(let reason): return ("NOT SAVED — \(reason.uppercased())", .red)
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 30, weight: .bold, design: .monospaced))
                .foregroundColor(.pla)
            Text(label)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundColor(.chrome)
        }
        .frame(maxWidth: .infinity)
    }

    var body: some View {
        VStack(spacing: 26) {
            Text(headline.0)
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundColor(headline.1)
                .multilineTextAlignment(.center)
                .animation(.default, value: camera.saveState)
            HStack {
                stat(String(format: "%d:%02d", Int(summary.duration) / 60,
                            Int(summary.duration) % 60), "RECORDED")
                stat("\(Int(summary.coverageDeg))°", "PAN COVERED")
                stat("\(Int(summary.targetHeld * 100))%", "TARGET HELD")
            }
            if let hr = summary.hr {
                Text("♥ \(hr.lowerBound)–\(hr.upperBound) bpm")
                    .font(.system(size: 16, weight: .semibold, design: .monospaced))
                    .foregroundColor(.red)
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .presentationDetents([.height(260)])
    }
}

// MARK: - first-launch setup guide (doubles as the demo script)

struct SetupGuide: View {
    let rigLinked: Bool
    let targetSet: Bool
    let recording: Bool
    let dismiss: () -> Void

    private func step(_ n: Int, _ text: String, done: Bool) -> some View {
        HStack(spacing: 14) {
            Image(systemName: done ? "checkmark.circle.fill" : "\(n).circle")
                .font(.system(size: 26))
                .foregroundColor(done ? .green : .chrome)
            Text(text)
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundColor(done ? .white : .chrome)
            Spacer()
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text("HooperGPT setup")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            step(1, "Link the rig: settings, enter the laptop's IP", done: rigLinked)
            step(2, "Tap a player or the ball to lock it, or let AUTO follow the ball", done: targetSet)
            step(3, "Hit record. The rig does the rest", done: recording)
            Button(action: dismiss) {
                Text(rigLinked && targetSet && recording ? "Rolling, dismiss" : "Got it")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
            .tint(Theme.accent)
        }
        .padding(24)
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .padding(24)
    }
}

// MARK: - bubble level under the pan scale (green = tripod level)

struct LevelLine: View {
    let roll: Double
    let isLevel: Bool

    var body: some View {
        ZStack {
            Rectangle().fill(Color(white: 0.25)).frame(width: 72, height: 1)
            Rectangle()
                .fill(isLevel ? Color.green : Color.chrome)
                .frame(width: 60, height: 2)
                .rotationEffect(.degrees(-roll))
                .animation(.linear(duration: 0.1), value: roll)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - court-coverage wedge: what the sweep has covered this play

struct CoverageWedge: View {
    let angle: Double       // current servo angle
    let swept: ClosedRange<Double>

    private func rad(_ servoDeg: Double) -> Double {
        // servo 40..140 -> screen angle: 90 points up, ends spread ±50
        (270 + (servoDeg - 90)) * .pi / 180
    }

    var body: some View {
        Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height - 6)
            let r = size.height - 12
            var lim = Path()
            lim.addArc(center: c, radius: r, startAngle: .radians(rad(40)),
                       endAngle: .radians(rad(140)), clockwise: false)
            ctx.stroke(lim, with: .color(.init(white: 0.35)), lineWidth: 1)
            if swept.upperBound - swept.lowerBound > 0.5 {
                var fill = Path()
                fill.move(to: c)
                fill.addArc(center: c, radius: r, startAngle: .radians(rad(swept.lowerBound)),
                            endAngle: .radians(rad(swept.upperBound)), clockwise: false)
                fill.closeSubpath()
                ctx.fill(fill, with: .color(.servo.opacity(0.28)))
            }
            var needle = Path()
            needle.move(to: c)
            needle.addLine(to: CGPoint(x: c.x + r * cos(rad(angle)),
                                       y: c.y + r * sin(rad(angle))))
            ctx.stroke(needle, with: .color(.pla), lineWidth: 2)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 3, y: c.y - 3, width: 6, height: 6)),
                     with: .color(.pla))
        }
    }
}

// MARK: - Vision-only fallback overlays (no trained detector): person rings and the tracked box

struct PlayerRings: View {
    let players: [CGRect]   // Vision-normalized, origin bottom-left
    let locked: CGRect?
    let frameSize: CGSize

    var body: some View {
        GeometryReader { geo in
            let map = ViewMapping(imageSize: frameSize, viewSize: geo.size)
            ForEach(Array(players.enumerated()), id: \.offset) { _, box in
                // skip the ring that overlaps the locked target's brackets
                if locked.map({ hypot($0.midX - box.midX, $0.midY - box.midY) > 0.06 }) ?? true {
                    let r = map.viewRect(fromVision: box)
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(Color.white.opacity(0.55), lineWidth: 1.2)
                        .frame(width: r.width, height: r.height)
                        .position(x: r.midX, y: r.midY)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

struct TargetBrackets: View {
    let box: CGRect  // Vision-normalized, origin bottom-left
    let frameSize: CGSize

    var body: some View {
        GeometryReader { geo in
            let r = ViewMapping(imageSize: frameSize, viewSize: geo.size).viewRect(fromVision: box)
            let arm = min(r.width, r.height) * 0.28
            Path { p in
                for (cx, cy, dx, dy) in [(r.minX, r.minY, 1.0, 1.0), (r.maxX, r.minY, -1.0, 1.0),
                                         (r.minX, r.maxY, 1.0, -1.0), (r.maxX, r.maxY, -1.0, -1.0)] {
                    p.move(to: CGPoint(x: cx + dx * arm, y: cy))
                    p.addLine(to: CGPoint(x: cx, y: cy))
                    p.addLine(to: CGPoint(x: cx, y: cy + dy * arm))
                }
            }
            .stroke(Theme.accent, lineWidth: 2.5)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

// MARK: - live timecode while recording

struct TimecodeView: View {
    let since: Date

    var body: some View {
        TimelineView(.periodic(from: since, by: 1)) { context in
            let s = Int(context.date.timeIntervalSince(since))
            HStack(spacing: 6) {
                Circle().fill(.red).frame(width: 8, height: 8)
                    .opacity(s % 2 == 0 ? 1 : 0.35)
                Text(String(format: "%02d:%02d", s / 60, s % 60))
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)
            }
        }
    }
}

/// UIKit wrapper for the AVCaptureVideoPreviewLayer. The host view re-frames
/// the layer in layoutSubviews — updateUIView does NOT run on layout, which
/// left the preview at zero size (black screen) before.
final class PreviewHostView: UIView {
    var previewLayer: AVCaptureVideoPreviewLayer? {
        didSet {
            oldValue?.removeFromSuperlayer()
            if let l = previewLayer {
                layer.addSublayer(l)
                setNeedsLayout()
            }
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        previewLayer?.frame = bounds
    }
}

struct CameraPreview: UIViewRepresentable {
    let layer: AVCaptureVideoPreviewLayer

    func makeUIView(context: Context) -> PreviewHostView {
        let view = PreviewHostView()
        view.previewLayer = layer
        return view
    }

    func updateUIView(_ view: PreviewHostView, context: Context) {
        if view.previewLayer !== layer { view.previewLayer = layer }
    }
}
