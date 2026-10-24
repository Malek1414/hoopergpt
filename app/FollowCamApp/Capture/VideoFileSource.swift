import AVFoundation
import CoreMedia
import QuartzCore

/// Plays a video file as if it were the camera: upright BGRA frames at the clip's own pace,
/// looping, each re-timed onto the host clock (the clock camera frames carry), so tracking, stats
/// and multi-cam sightings treat them exactly like live frames. Used by "Analyze a video" and to
/// stand in for a second phone in multi-cam tests.
final class VideoFileSource {
    var onSample: ((CMSampleBuffer) -> Void)?

    private let url: URL
    private let queue: DispatchQueue
    private var reader: AVAssetReader?
    private var output: AVAssetReaderOutput?
    private var timer: DispatchSourceTimer?
    private var composition: AVVideoComposition?
    private var asset: AVURLAsset?
    private var tracks: [AVAssetTrack] = []
    private var frameInterval: Double = 1.0 / 30
    private var stopped = false

    init(url: URL, queue: DispatchQueue) {
        self.url = url
        self.queue = queue
    }

    func start() {
        Task {
            let asset = AVURLAsset(url: url)
            guard let tracks = try? await asset.loadTracks(withMediaType: .video), let track = tracks.first else { return }
            let fps = (try? await track.load(.nominalFrameRate)) ?? 30
            // The composition applies the track's rotation, so phone clips come out upright.
            let composition = try? await AVVideoComposition.videoComposition(withPropertiesOf: asset)
            queue.async {
                self.asset = asset
                self.tracks = tracks
                self.composition = composition
                self.frameInterval = 1.0 / Double(fps > 1 ? min(fps, 60) : 30)
                self.openReader()
                self.startTimer()
            }
        }
    }

    func stop() {
        queue.async {
            self.stopped = true
            self.timer?.cancel()
            self.timer = nil
            self.reader?.cancelReading()
            self.reader = nil
        }
    }

    /// On `queue`.
    private func openReader() {
        guard let asset, let reader = try? AVAssetReader(asset: asset) else { return }
        let settings: [String: Any] = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        let out: AVAssetReaderOutput
        if let composition {
            let c = AVAssetReaderVideoCompositionOutput(videoTracks: tracks, videoSettings: settings)
            c.videoComposition = composition
            out = c
        } else if let track = tracks.first {
            out = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
        } else {
            return
        }
        out.alwaysCopiesSampleData = false
        guard reader.canAdd(out) else { return }
        reader.add(out)
        reader.startReading()
        self.reader = reader
        output = out
    }

    /// On `queue`.
    private func startTimer() {
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now(), repeating: frameInterval, leeway: .milliseconds(2))
        t.setEventHandler { [weak self] in self?.tick() }
        t.resume()
        timer = t
    }

    /// On `queue`: hand over the next frame, restarting the clip at its end.
    private func tick() {
        guard !stopped else { return }
        var sample = output?.copyNextSampleBuffer()
        if sample == nil {
            reader?.cancelReading()
            openReader()
            sample = output?.copyNextSampleBuffer()
        }
        guard let sample, let retimed = Self.retime(sample, to: CACurrentMediaTime(), duration: frameInterval) else { return }
        onSample?(retimed)
    }

    private static func retime(_ s: CMSampleBuffer, to seconds: TimeInterval, duration: Double) -> CMSampleBuffer? {
        var timing = CMSampleTimingInfo(duration: CMTime(seconds: duration, preferredTimescale: 600),
                                        presentationTimeStamp: CMTime(seconds: seconds, preferredTimescale: 1_000_000_000),
                                        decodeTimeStamp: .invalid)
        var out: CMSampleBuffer?
        CMSampleBufferCreateCopyWithNewTiming(allocator: nil, sampleBuffer: s, sampleTimingEntryCount: 1,
                                              sampleTimingArray: &timing, sampleBufferOut: &out)
        return out
    }
}
