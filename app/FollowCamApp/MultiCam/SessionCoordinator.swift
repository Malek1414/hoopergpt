import CoreGraphics
import Foundation
import MultipeerConnectivity
import QuartzCore

/// Pairs the phones of one multi-cam game over MultipeerConnectivity (Bluetooth discovery plus
/// peer-to-peer Wi-Fi). One phone hosts; the others browse, join, sync their clocks to the host
/// (NTP style) and start and stop recording when the host says so. The host fuses everybody's
/// ball sightings, its own included.
///
/// Host time is the host's `CACurrentMediaTime() * 1000`, the clock AVFoundation stamps frames with.
///
/// Threading: call the public methods on the main thread; `send`, `sendThumbnail` and `hostNowMs`
/// may be called from any thread. Multipeer callbacks hop to main, and every @Published change
/// happens on main.
///
/// `leave()` and a dropped host end the connection but keep `sessionID`, the clock offset and
/// `fusion`, so a recording that was running can still be given its sidecar and report.
/// `host(name:)` and `browse(name:)` start fresh.
final class SessionCoordinator: NSObject, ObservableObject {
    enum Role: Equatable { case idle, hosting, browsing, joined(host: String) }

    struct Peer: Identifiable, Equatable {
        let id: String
        var name: String
        var connected: Bool
        /// Joiner: the measured host offset (host - local). Host: a rough estimate from that
        /// phone's pings (host receive - phone send, so it includes one one-way delay).
        var offsetMs: Double?
        var lastSighting: Sighting?
        var thumbnail: Data?
    }

    static let serviceType = "hoopergpt"
    /// How far ahead the host schedules a recording start, so every phone has the command first.
    static let recordLeadMs = 600.0

    @Published private(set) var role: Role = .idle
    /// Host: the joined phones. Joiner: the host.
    @Published private(set) var peers: [Peer] = []
    /// While browsing: display names of the hosts found.
    @Published private(set) var nearbyHosts: [String] = []
    /// Host only; includes the host's own sightings. Reset when recording starts.
    @Published private(set) var fusion = CoverageFusion()
    @Published private(set) var lastError: String?
    @Published private(set) var sessionID: UUID?

    let viewID: UUID
    /// (session, startHostMs), called on main at the scheduled local start time.
    var onRecord: ((UUID, Double) -> Void)?
    var onStop: (() -> Void)?
    /// Sent in `hello`; set it to the device model before joining.
    var deviceName = ProcessInfo.processInfo.hostName

    private var me: MCPeerID?
    private var session: MCSession?
    private var advertiser: MCNearbyServiceAdvertiser?
    private var browser: MCNearbyServiceBrowser?
    /// Browsing: hosts found, in the order found.
    private var found: [(peer: MCPeerID, session: UUID?)] = []
    /// Joiner: the host being joined or joined.
    private var hostPeer: MCPeerID?
    /// Host: Multipeer peer -> `Peer.id`.
    private var peerKeys: [MCPeerID: String] = [:]
    /// Host: recent (host receive - phone send) per peer, from pings.
    private var pingGaps: [MCPeerID: [Double]] = [:]
    private var pendingRecord: DispatchWorkItem?
    /// Bumped on every teardown; scheduled pings from an older connection see it and stop.
    private var generation = 0

    private struct ClockState {
        var sync = ClockSync()
        var isHost = false
    }
    private let clockLock = NSLock()
    private var clockState = ClockState()

    init(viewID: UUID = UUID()) {
        self.viewID = viewID
        super.init()
    }

    deinit {
        advertiser?.stopAdvertisingPeer()
        browser?.stopBrowsingForPeers()
        session?.disconnect()
    }

    // MARK: clock

    static func nowMs() -> Double { CACurrentMediaTime() * 1000 }

    /// Local `CACurrentMediaTime() * 1000` plus the host offset (0 on the host and before sync).
    func hostNowMs() -> Double {
        Self.nowMs() + withClock { $0.sync.offsetMs ?? 0 }
    }

    var clockOffsetMs: Double? { withClock { $0.isHost ? 0 : $0.sync.offsetMs } }
    var clockErrorMs: Double? { withClock { $0.isHost ? 0 : $0.sync.errorMs } }

    private func withClock<T>(_ body: (inout ClockState) -> T) -> T {
        clockLock.lock()
        defer { clockLock.unlock() }
        return body(&clockState)
    }

    // MARK: roles

    func host(name: String) {
        teardown()
        lastError = nil
        let me = MCPeerID(displayName: Self.peerName(name))
        let session = MCSession(peer: me, securityIdentity: nil, encryptionPreference: .required)
        session.delegate = self
        let sid = UUID()
        let advertiser = MCNearbyServiceAdvertiser(peer: me, discoveryInfo: ["session": sid.uuidString],
                                                   serviceType: Self.serviceType)
        advertiser.delegate = self
        self.me = me
        self.session = session
        self.advertiser = advertiser
        sessionID = sid
        fusion = CoverageFusion()
        withClock { $0 = ClockState(sync: ClockSync(), isHost: true) }
        role = .hosting
        advertiser.startAdvertisingPeer()
    }

    func browse(name: String) {
        teardown()
        lastError = nil
        let me = MCPeerID(displayName: Self.peerName(name))
        let session = MCSession(peer: me, securityIdentity: nil, encryptionPreference: .required)
        session.delegate = self
        let browser = MCNearbyServiceBrowser(peer: me, serviceType: Self.serviceType)
        browser.delegate = self
        self.me = me
        self.session = session
        self.browser = browser
        sessionID = nil
        fusion = CoverageFusion()
        withClock { $0 = ClockState() }
        role = .browsing
        browser.startBrowsingForPeers()
    }

    func join(_ hostName: String) {
        guard role == .browsing, let browser, let session else { return }
        guard let host = found.first(where: { $0.peer.displayName == hostName }) else {
            lastError = "\(hostName) is no longer nearby."
            return
        }
        lastError = nil
        hostPeer = host.peer
        sessionID = host.session
        browser.invitePeer(host.peer, to: session, withContext: nil, timeout: 20)
    }

    func leave() {
        teardown()
    }

    // MARK: recording

    func startRecording() {
        guard role == .hosting, let sid = sessionID else { return }
        let start = hostNowMs() + Self.recordLeadMs
        fusion = CoverageFusion()
        transmit(.record(session: sid, startHostMs: start), to: session?.connectedPeers ?? [], mode: .reliable)
        scheduleRecord(session: sid, startHostMs: start, localStartMs: start)
    }

    func stopRecording() {
        guard role == .hosting else { return }
        transmit(.stop, to: session?.connectedPeers ?? [], mode: .reliable)
        pendingRecord?.cancel()
        pendingRecord = nil
        onStop?()
    }

    func send(_ s: Sighting) {
        onMain { [self] in
            switch role {
            case .hosting:
                addToFusion(s)
            case .joined:
                // Unsynced timestamps would land in the wrong slots on the host.
                guard clockOffsetMs != nil, let host = hostPeer else { return }
                transmit(.sighting(s), to: [host], mode: .unreliable)
            case .idle, .browsing:
                break
            }
        }
    }

    func sendThumbnail(_ jpeg: Data) {
        onMain { [self] in
            guard case .joined = role, let host = hostPeer else { return }
            transmit(.thumbnail(view: viewID, jpeg: jpeg), to: [host], mode: .unreliable)
        }
    }

    // MARK: internals (main thread)

    private func teardown() {
        generation += 1
        pendingRecord?.cancel()
        pendingRecord = nil
        advertiser?.delegate = nil
        advertiser?.stopAdvertisingPeer()
        advertiser = nil
        browser?.delegate = nil
        browser?.stopBrowsingForPeers()
        browser = nil
        session?.delegate = nil
        session?.disconnect()
        session = nil
        me = nil
        hostPeer = nil
        found = []
        peerKeys = [:]
        pingGaps = [:]
        role = .idle
        peers = []
        nearbyHosts = []
    }

    private func transmit(_ m: MultiCamMessage, to targets: [MCPeerID], mode: MCSessionSendDataMode) {
        guard let session, !targets.isEmpty, let data = try? m.encoded() else { return }
        try? session.send(data, toPeers: targets, with: mode)
    }

    private func addToFusion(_ s: Sighting) {
        // A timestamp far from now is unsynced or garbage; it would only pollute the slots.
        guard abs(s.hostMs - hostNowMs()) <= 10_000 else { return }
        fusion.add(s)
    }

    private func scheduleRecord(session sid: UUID, startHostMs: Double, localStartMs: Double) {
        pendingRecord?.cancel()
        // Never wait more than 3 s: a bad offset must not push the start out of reach.
        let delayMs = min(max(localStartMs - Self.nowMs(), 0), 3000)
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.pendingRecord = nil
            self.onRecord?(sid, startHostMs)
        }
        pendingRecord = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delayMs / 1000, execute: work)
    }

    private func didJoin(_ host: MCPeerID) {
        browser?.delegate = nil
        browser?.stopBrowsingForPeers()
        browser = nil
        found = []
        nearbyHosts = []
        let name = host.displayName
        role = .joined(host: name)
        peers = [Peer(id: name, name: name, connected: true, offsetMs: nil, lastSighting: nil, thumbnail: nil)]
        transmit(.hello(name: me?.displayName ?? "", device: deviceName), to: [host], mode: .reliable)
        sendPings(8)
        scheduleResync(generation)
    }

    private func sendPings(_ n: Int) {
        let gen = generation
        for i in 0..<n {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1 * Double(i)) { [weak self] in
                guard let self, self.generation == gen, let host = self.hostPeer else { return }
                self.transmit(.ping(t0: Self.nowMs()), to: [host], mode: .reliable)
            }
        }
    }

    private func scheduleResync(_ gen: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 30) { [weak self] in
            guard let self, self.generation == gen else { return }
            self.sendPings(4)
            self.scheduleResync(gen)
        }
    }

    private func hostDropped() {
        let name = hostPeer?.displayName ?? "the host"
        teardown()
        lastError = "Lost the connection to \(name)."
    }

    /// `Peer.id` for a Multipeer peer: its display name, suffixed when another connected phone
    /// already uses that name. A dropped entry with the same name is reused (the phone rejoined).
    private func key(for peerID: MCPeerID) -> String {
        if let k = peerKeys[peerID] { return k }
        let base = peerID.displayName
        var k = base
        var n = 2
        while peers.contains(where: { $0.id == k && $0.connected }) {
            k = "\(base) \(n)"
            n += 1
        }
        peerKeys = peerKeys.filter { $0.value != k }
        peerKeys[peerID] = k
        return k
    }

    private func updatePeer(_ peerID: MCPeerID, _ change: (inout Peer) -> Void) {
        let k = key(for: peerID)
        if let i = peers.firstIndex(where: { $0.id == k }) {
            change(&peers[i])
        } else {
            var p = Peer(id: k, name: peerID.displayName, connected: true, offsetMs: nil, lastSighting: nil, thumbnail: nil)
            change(&p)
            peers.append(p)
        }
    }

    private func handle(_ message: MultiCamMessage, from peerID: MCPeerID, receivedMs: Double) {
        switch message {
        case .hello(let name, _):
            guard role == .hosting else { return }
            updatePeer(peerID) {
                $0.name = name
                $0.connected = true
            }
        case .ping(let t0):
            guard role == .hosting else { return }
            var gaps = pingGaps[peerID, default: []]
            gaps.append(receivedMs - t0)
            if gaps.count > 8 { gaps.removeFirst(gaps.count - 8) }
            pingGaps[peerID] = gaps
            updatePeer(peerID) { $0.offsetMs = gaps.min() }
        case .pong(let t0, let t1, let t2):
            guard peerID == hostPeer, case .joined = role else { return }
            let offset = withClock { state -> Double? in
                state.sync.add(ClockSample(t0: t0, t1: t1, t2: t2, t3: receivedMs))
                return state.sync.offsetMs
            }
            if !peers.isEmpty { peers[0].offsetMs = offset }
        case .record(let sid, let startHostMs):
            guard peerID == hostPeer, case .joined = role else { return }
            sessionID = sid
            scheduleRecord(session: sid, startHostMs: startHostMs, localStartMs: startHostMs - (clockOffsetMs ?? 0))
        case .stop:
            guard peerID == hostPeer, case .joined = role else { return }
            pendingRecord?.cancel()
            pendingRecord = nil
            onStop?()
        case .sighting(let s):
            guard role == .hosting else { return }
            updatePeer(peerID) { $0.lastSighting = s }
            addToFusion(s)
        case .thumbnail(_, let jpeg):
            guard role == .hosting else { return }
            updatePeer(peerID) { $0.thumbnail = jpeg }
        }
    }

    private func onMain(_ work: @escaping () -> Void) {
        if Thread.isMainThread { work() } else { DispatchQueue.main.async(execute: work) }
    }

    /// MCPeerID throws on an empty name or one over 63 bytes of UTF-8.
    private static func peerName(_ name: String) -> String {
        var s = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { s = "HooperGPT" }
        while s.utf8.count > 63 { s.removeLast() }
        return s
    }
}

// MARK: - MCSessionDelegate

extension SessionCoordinator: MCSessionDelegate {
    func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        DispatchQueue.main.async { [weak self] in
            guard let self, session === self.session else { return }
            switch self.role {
            case .hosting:
                switch state {
                case .connected: self.updatePeer(peerID) { $0.connected = true }
                case .notConnected:
                    if self.peerKeys[peerID] != nil { self.updatePeer(peerID) { $0.connected = false } }
                    self.pingGaps[peerID] = nil
                case .connecting: break
                @unknown default: break
                }
            case .browsing:
                guard peerID == self.hostPeer else { return }
                if state == .connected {
                    self.didJoin(peerID)
                } else if state == .notConnected {
                    self.lastError = "Could not join \(peerID.displayName)."
                    self.hostPeer = nil
                }
            case .joined:
                guard peerID == self.hostPeer, state == .notConnected else { return }
                self.hostDropped()
            case .idle:
                break
            }
        }
    }

    func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        // Stamp first: t1 (host) and t3 (joiner) should not include any queueing on main.
        let receivedMs = Self.nowMs()
        guard let message = try? MultiCamMessage.decode(data) else { return }
        if case .ping(let t0) = message,
           let pong = try? MultiCamMessage.pong(t0: t0, t1: receivedMs, t2: Self.nowMs()).encoded() {
            // Answered straight from the callback queue, so main-queue load stays out of the round trip.
            try? session.send(pong, toPeers: [peerID], with: .reliable)
        }
        DispatchQueue.main.async { [weak self] in
            guard let self, session === self.session else { return }
            self.handle(message, from: peerID, receivedMs: receivedMs)
        }
    }

    func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {}

    func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String,
                 fromPeer peerID: MCPeerID, with progress: Progress) {}

    func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String,
                 fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {}
}

// MARK: - MCNearbyServiceAdvertiserDelegate

extension SessionCoordinator: MCNearbyServiceAdvertiserDelegate {
    func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID,
                    withContext context: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        DispatchQueue.main.async { [weak self] in
            guard let self, advertiser === self.advertiser, self.role == .hosting, let session = self.session else {
                invitationHandler(false, nil)
                return
            }
            invitationHandler(true, session)
        }
    }

    func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didNotStartAdvertisingPeer error: Error) {
        DispatchQueue.main.async { [weak self] in
            guard let self, advertiser === self.advertiser else { return }
            self.teardown()
            self.lastError = "Could not host: \(error.localizedDescription)"
        }
    }
}

// MARK: - MCNearbyServiceBrowserDelegate

extension SessionCoordinator: MCNearbyServiceBrowserDelegate {
    func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        let sid = info?["session"].flatMap(UUID.init(uuidString:))
        DispatchQueue.main.async { [weak self] in
            guard let self, browser === self.browser else { return }
            self.found.removeAll { $0.peer == peerID }
            self.found.append((peerID, sid))
            self.refreshNearby()
        }
    }

    func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {
        DispatchQueue.main.async { [weak self] in
            guard let self, browser === self.browser else { return }
            self.found.removeAll { $0.peer == peerID }
            self.refreshNearby()
        }
    }

    func browser(_ browser: MCNearbyServiceBrowser, didNotStartBrowsingForPeers error: Error) {
        DispatchQueue.main.async { [weak self] in
            guard let self, browser === self.browser else { return }
            self.teardown()
            self.lastError = "Could not look for hosts: \(error.localizedDescription)"
        }
    }

    private func refreshNearby() {
        var names: [String] = []
        for f in found where !names.contains(f.peer.displayName) { names.append(f.peer.displayName) }
        nearbyHosts = names
    }
}
