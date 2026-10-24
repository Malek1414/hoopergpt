import AVFoundation
import CoreMedia
import SwiftUI
import UIKit

/// Shows the frames the detector analysed, so every box is drawn on the exact picture it was found
/// in. The live preview layer showed the newest frame while the boxes came from one 30-60 ms older,
/// which is why they trailed (and, with prediction on top, swam). The cost is that the picture is
/// one inference behind real time, which nobody notices on a tripod.
///
/// `show` is called on the main thread in the same run-loop turn as the overlay's state change, so
/// the picture and its boxes go out in the same Core Animation commit.
final class DisplayHandle {
    fileprivate weak var view: SampleBufferView?
    private var format: CMVideoFormatDescription?

    func show(_ pixelBuffer: CVPixelBuffer, pts: TimeInterval) {
        guard let layer = view?.displayLayer else { return }
        if format == nil || !CMVideoFormatDescriptionMatchesImageBuffer(format!, imageBuffer: pixelBuffer) {
            var f: CMVideoFormatDescription?
            CMVideoFormatDescriptionCreateForImageBuffer(allocator: nil, imageBuffer: pixelBuffer, formatDescriptionOut: &f)
            format = f
        }
        guard let format else { return }
        var timing = CMSampleTimingInfo(duration: .invalid,
                                        presentationTimeStamp: CMTime(seconds: pts, preferredTimescale: 1_000_000_000),
                                        decodeTimeStamp: .invalid)
        var sample: CMSampleBuffer?
        CMSampleBufferCreateReadyWithImageBuffer(allocator: nil, imageBuffer: pixelBuffer, formatDescription: format,
                                                 sampleTiming: &timing, sampleBufferOut: &sample)
        guard let sample else { return }
        if let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: true),
           CFArrayGetCount(attachments) > 0 {
            let dict = unsafeBitCast(CFArrayGetValueAtIndex(attachments, 0), to: CFMutableDictionary.self)
            CFDictionarySetValue(dict, Unmanaged.passUnretained(kCMSampleAttachmentKey_DisplayImmediately).toOpaque(),
                                 Unmanaged.passUnretained(kCFBooleanTrue).toOpaque())
        }
        let renderer = layer.sampleBufferRenderer
        if renderer.status == .failed { renderer.flush() }
        renderer.enqueue(sample)
    }
}

final class SampleBufferView: UIView {
    override class var layerClass: AnyClass { AVSampleBufferDisplayLayer.self }
    var displayLayer: AVSampleBufferDisplayLayer { layer as! AVSampleBufferDisplayLayer }
}

struct SyncedPreview: UIViewRepresentable {
    let handle: DisplayHandle
    var fit = false

    func makeUIView(context: Context) -> SampleBufferView {
        let v = SampleBufferView()
        v.displayLayer.videoGravity = fit ? .resizeAspect : .resizeAspectFill
        v.backgroundColor = .black
        handle.view = v
        return v
    }

    func updateUIView(_ view: SampleBufferView, context: Context) {
        handle.view = view
    }
}
