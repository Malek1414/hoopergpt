import AVFoundation
import CoreMedia
import Foundation
import HaishinKit
import Logboard
import RTMPHaishinKit
import VideoToolbox

/// Publishes our own camera and microphone sample buffers to an RTMP(S) server with HaishinKit.
///
/// Frames go through one `AsyncStream` (newest 90 kept) into a single consumer task that awaits
/// `RTMPStream.append`, so order is kept and the capture threads never block. Frames are dropped
/// unless the stream is live. A dropped connection is retried with backoff 1, 2, 4, 8, 8 ... s.
///
/// The stream key is never logged: HaishinKit's loggers are switched to `NullAppender`, and error
/// messages are built from fixed strings with the key scrubbed out.
final class LiveStreamer: ObservableObject, @unchecked Sendable {
    enum State: Equatable {
        case idle
        case connecting
        case live(since: Date)
        case reconnecting(attempt: Int)
        case failed(String)
    }

    /// Main thread only.
    @Published private(set) var state: State = .idle
    /// Video frames handed to the encoder in the last second. Main thread only.
    @Published private(set) var fps: Int = 0

    static let queueDepth = 90
    /// Consecutive failed attempts of a user-started stream before `.failed`.
    static let startAttempts = 3

    private let pipeLock = NSLock()
    private var pipe: Pipe?             // guarded by pipeLock
    private var generation = 0          // main thread only
    private var session: Task<Void, Never>?
    private var consumer: Task<Void, Never>?
    private var ticker: Task<Void, Never>?

    init() {
        _ = Self.silenceHaishinKitLogs
    }

    deinit {
        session?.cancel()
        consumer?.cancel()
        ticker?.cancel()
        pipe?.close()
    }

    /// landscape: 1280x720 / 1920x1080, else 720x1280 / 1080x1920.
    func start(_ target: StreamTarget, quality: StreamQuality, landscape: Bool) {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { self.start(target, quality: quality, landscape: landscape) }
            return
        }
        teardown()
        generation += 1
        let gen = generation
        state = .connecting
        fps = 0

        let pipe = Pipe()
        let frames = pipe.open()
        pipeLock.withLock { self.pipe = pipe }

        consumer = Task.detached(priority: .userInitiated) {
            await Self.consume(frames, pipe: pipe)
        }
        ticker = Task.detached { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }
                let sent = pipe.takeSentVideo()
                DispatchQueue.main.async {
                    guard let self, self.generation == gen else { return }
                    self.fps = sent
                }
            }
        }
        let report: @Sendable (State) -> Void = { [weak self] newState in
            DispatchQueue.main.async {
                guard let self, self.generation == gen else { return }
                self.state = newState
                if case .live = newState {} else { self.fps = 0 }
            }
        }
        let video = Self.videoSettings(quality, landscape: landscape)
        let audio = AudioCodecSettings(bitRate: StreamQuality.audioBitRate, format: .aac)
        session = Task.detached(priority: .userInitiated) {
            await Self.run(target: target, video: video, audio: audio, pipe: pipe, report: report)
        }
    }

    /// Cancels everything (connecting, live or reconnecting) and returns to `.idle`.
    func stop() {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { self.stop() }
            return
        }
        teardown()
        generation += 1
        state = .idle
        fps = 0
    }

    /// Any thread, never blocks, keeps order. Dropped unless live.
    func appendVideo(_ sample: CMSampleBuffer) {
        currentPipe()?.push(.video(sample))
    }

    /// Any thread, never blocks, keeps order. Dropped unless live. Linear PCM only.
    func appendAudio(_ sample: CMSampleBuffer) {
        currentPipe()?.push(.audio(sample))
    }

    // MARK: - Private

    private func currentPipe() -> Pipe? {
        pipeLock.withLock { pipe }
    }

    private func teardown() {
        session?.cancel()
        session = nil
        consumer?.cancel()
        consumer = nil
        ticker?.cancel()
        ticker = nil
        let old: Pipe? = pipeLock.withLock {
            let old = pipe
            pipe = nil
            return old
        }
        old?.close()
    }

    /// HaishinKit logs outgoing RTMP commands (the publish name is the stream key) at trace level and
    /// dumps undecodable server messages at error level. Route both loggers to `NullAppender` so
    /// nothing from HaishinKit reaches the console or the unified log.
    private static let silenceHaishinKitLogs: Void = {
        for identifier in [kHaishinKitIdentifier, kRTMPHaishinKitIdentifier] {
            let logger = LBLogger.with(identifier)
            logger.level = .error
            logger.appender = NullAppender.shared
        }
    }()

    static func videoSettings(_ quality: StreamQuality, landscape: Bool) -> VideoCodecSettings {
        VideoCodecSettings(
            videoSize: quality.videoSize(landscape: landscape),
            bitRate: quality.videoBitRate,
            profileLevel: kVTProfileLevel_H264_High_AutoLevel as String,
            scalingMode: .trim,
            bitRateMode: .average,
            maxKeyFrameIntervalDuration: StreamQuality.keyFrameIntervalSeconds,
            expectedFrameRate: StreamQuality.frameRate
        )
    }

    /// Seconds to wait before retry `attempt` (1-based): 1, 2, 4, 8, 8 ...
    static func backoff(_ attempt: Int) -> UInt64 {
        UInt64(1 << min(max(attempt - 1, 0), 3))
    }

    private static func run(
        target: StreamTarget,
        video: VideoCodecSettings,
        audio: AudioCodecSettings,
        pipe: Pipe,
        report: @escaping @Sendable (State) -> Void
    ) async {
        var startFailures = 0
        var attempt = 0
        var wasLive = false
        while !Task.isCancelled {
            let connection = RTMPConnection()
            let stream = RTMPStream(connection: connection, fcPublishName: target.key)
            // Subscribe before connecting so a drop right after publish is not missed.
            let connectionStatus = await connection.status
            let streamStatus = await stream.status
            do {
                try await stream.setVideoSettings(video)
                try await stream.setAudioSettings(audio)
                _ = try await connection.connect(target.server.absoluteString)
                try Task.checkCancellation()
                _ = try await stream.publish(target.key)
                try Task.checkCancellation()
            } catch {
                try? await connection.close()
                if Task.isCancelled { return }
                if !wasLive {
                    startFailures += 1
                    if startFailures >= startAttempts {
                        report(.failed(message(for: error, key: target.key)))
                        return
                    }
                    try? await Task.sleep(nanoseconds: backoff(startFailures) * 1_000_000_000)
                } else {
                    attempt += 1
                    report(.reconnecting(attempt: attempt))
                    try? await Task.sleep(nanoseconds: backoff(attempt) * 1_000_000_000)
                }
                continue
            }

            startFailures = 0
            attempt = 0
            wasLive = true
            pipe.attach(stream)
            report(.live(since: Date()))
            await waitUntilDropped(connection: connection, connectionStatus: connectionStatus, streamStatus: streamStatus)
            pipe.attach(nil)
            try? await connection.close()
            if Task.isCancelled { return }
            attempt += 1
            report(.reconnecting(attempt: attempt))
            try? await Task.sleep(nanoseconds: backoff(attempt) * 1_000_000_000)
        }
    }

    private static let connectionDropCodes: Set<String> = [
        RTMPConnection.Code.connectClosed.rawValue,
        RTMPConnection.Code.connectFailed.rawValue,
        RTMPConnection.Code.connectAppshutdown.rawValue,
        RTMPConnection.Code.connectIdleTimeOut.rawValue,
        RTMPConnection.Code.connectRejected.rawValue,
    ]

    private static let streamDropCodes: Set<String> = [
        RTMPStream.Code.failed.rawValue,
        RTMPStream.Code.connectClosed.rawValue,
        RTMPStream.Code.connectFailed.rawValue,
        RTMPStream.Code.connectRejected.rawValue,
        RTMPStream.Code.publishBadName.rawValue,
    ]

    /// Returns when the connection or stream reports closed/failed, the socket is gone, or the task is cancelled.
    private static func waitUntilDropped(
        connection: RTMPConnection,
        connectionStatus: AsyncStream<RTMPStatus>,
        streamStatus: AsyncStream<RTMPStatus>
    ) async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                for await status in connectionStatus where connectionDropCodes.contains(status.code) { return }
            }
            group.addTask {
                for await status in streamStatus where streamDropCodes.contains(status.code) { return }
            }
            group.addTask {
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    if Task.isCancelled { return }
                    if await !connection.connected { return }
                }
            }
            await group.next()
            group.cancelAll()
        }
    }

    /// A user-facing message built from fixed text; never contains the key.
    static func message(for error: Error, key: String) -> String {
        let text: String
        switch error {
        case let error as RTMPConnection.Error:
            switch error {
            case .connectionTimedOut: text = "Connection timed out"
            case .socketErrorOccurred: text = "Could not reach the server"
            case .requestTimedOut: text = "The server did not answer"
            case .unsupportedCommand: text = "Unsupported server address"
            case .invalidState: text = "Connection error"
            case .requestFailed(let response): text = "Server refused the connection" + statusSuffix(response.status)
            }
        case let error as RTMPStream.Error:
            switch error {
            case .requestTimedOut: text = "The server did not accept the stream in time"
            case .requestFailed(let response): text = "Server refused the stream" + statusSuffix(response.status)
            case .unsupportedCodec: text = "Unsupported codec"
            case .invalidState: text = "Stream error"
            }
        default:
            text = "Could not start the stream"
        }
        return key.isEmpty ? text : text.replacingOccurrences(of: key, with: "***")
    }

    /// Only well-formed status codes like "NetStream.Publish.BadName"; server descriptions are dropped.
    private static func statusSuffix(_ status: RTMPStatus?) -> String {
        guard let code = status?.code, code.count <= 64,
              code.hasPrefix("NetConnection.") || code.hasPrefix("NetStream."),
              code.allSatisfy({ $0.isASCII && ($0.isLetter || $0 == ".") }) else { return "" }
        return " (\(code))"
    }

    private static func consume(_ frames: AsyncStream<Frame>, pipe: Pipe) async {
        var converter = PCMConverter()
        for await frame in frames {
            guard let stream = pipe.current else { continue }
            switch frame {
            case .video(let sample):
                await stream.append(sample)
                pipe.didSendVideo()
            case .audio(let sample):
                guard let (buffer, when) = converter.convert(sample) else { continue }
                await stream.append(buffer, when: when)
            }
        }
    }
}

private enum Frame: @unchecked Sendable {
    case video(CMSampleBuffer)
    case audio(CMSampleBuffer)
}

/// One per `start()`. Holds the frame queue and the RTMPStream frames go to while live.
private final class Pipe: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: AsyncStream<Frame>.Continuation?
    private var target: RTMPStream?
    private var sentVideo = 0

    func open() -> AsyncStream<Frame> {
        let (stream, continuation) = AsyncStream.makeStream(
            of: Frame.self,
            bufferingPolicy: .bufferingNewest(LiveStreamer.queueDepth)
        )
        lock.withLock { self.continuation = continuation }
        return stream
    }

    func close() {
        let continuation: AsyncStream<Frame>.Continuation? = lock.withLock {
            let old = self.continuation
            self.continuation = nil
            target = nil
            return old
        }
        continuation?.finish()
    }

    func attach(_ stream: RTMPStream?) {
        lock.withLock { target = stream }
    }

    var current: RTMPStream? {
        lock.withLock { target }
    }

    func push(_ frame: Frame) {
        lock.withLock {
            guard target != nil else { return }
            continuation?.yield(frame)
        }
    }

    func didSendVideo() {
        lock.withLock { sentVideo += 1 }
    }

    func takeSentVideo() -> Int {
        lock.withLock {
            let sent = sentVideo
            sentVideo = 0
            return sent
        }
    }
}

/// RTMPStream.append(CMSampleBuffer) ignores audio, so PCM sample buffers are copied into
/// AVAudioPCMBuffers stamped with host time (what HaishinKit's AAC encoder and RTMP timestamps use).
private struct PCMConverter {
    private var description: CMFormatDescription?
    private var format: AVAudioFormat?

    mutating func convert(_ sample: CMSampleBuffer) -> (AVAudioPCMBuffer, AVAudioTime)? {
        guard let desc = CMSampleBufferGetFormatDescription(sample),
              CMFormatDescriptionGetMediaType(desc) == kCMMediaType_Audio,
              let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(desc)?.pointee,
              asbd.mFormatID == kAudioFormatLinearPCM,
              CMSampleBufferDataIsReady(sample) else { return nil }
        if description != desc {
            description = desc
            format = AVAudioFormat(cmAudioFormatDescription: desc)
        }
        let frameCount = CMSampleBufferGetNumSamples(sample)
        let pts = CMSampleBufferGetPresentationTimeStamp(sample)
        guard let format, frameCount > 0, pts.isValid, format.sampleRate > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frameCount)) else { return nil }
        buffer.frameLength = AVAudioFrameCount(frameCount)
        let status = CMSampleBufferCopyPCMDataIntoAudioBufferList(
            sample, at: 0, frameCount: Int32(frameCount), into: buffer.mutableAudioBufferList
        )
        guard status == noErr else { return nil }
        let rate = format.sampleRate
        let sampleTime = CMTimeConvertScale(pts, timescale: Int32(rate), method: .roundHalfAwayFromZero).value
        let when = AVAudioTime(hostTime: AVAudioTime.hostTime(forSeconds: pts.seconds), sampleTime: sampleTime, atRate: rate)
        return (buffer, when)
    }
}
