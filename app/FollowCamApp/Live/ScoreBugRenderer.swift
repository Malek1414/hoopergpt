import CoreGraphics
import CoreImage
import CoreMedia
import CoreText
import CoreVideo
import Foundation

struct ScoreBug: Equatable {
    var home: String
    var away: String
    var homeScore: Int
    var awayScore: Int

    var text: String { "\(home)  \(homeScore) - \(awayScore)  \(away)" }
}

/// Burns the score bug into stream frames only (never the local recording).
/// Not thread safe: call from one queue (the capture output queue).
final class ScoreBugRenderer {
    private let context = CIContext(options: [.cacheIntermediates: false])
    private let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    private var cachedBug: ScoreBug?
    private var cachedWidth = 0
    private var cachedImage: CIImage?
    private var pool: CVPixelBufferPool?
    private var poolWidth = 0
    private var poolHeight = 0
    private var poolFormat: OSType = 0

    /// Composites the bug (top-centre glass panel: HOME 12 - 10 AWAY) onto a copy of the frame; nil on failure.
    func render(_ bug: ScoreBug, onto pixelBuffer: CVPixelBuffer) -> CVPixelBuffer? {
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let format = CVPixelBufferGetPixelFormatType(pixelBuffer)
        guard width > 0, height > 0,
              let overlay = bugImage(bug, frameWidth: width),
              let output = makeOutput(width: width, height: height, format: format) else { return nil }
        let extent = overlay.extent
        let margin = CGFloat(height) * 0.035
        let x = ((CGFloat(width) - extent.width) / 2).rounded()
        let y = (CGFloat(height) - extent.height - margin).rounded()
        let frame = CIImage(cvPixelBuffer: pixelBuffer)
        let composed = overlay.transformed(by: CGAffineTransform(translationX: x, y: y)).composited(over: frame)
        context.render(composed, to: output, bounds: CGRect(x: 0, y: 0, width: width, height: height), colorSpace: colorSpace)
        CVBufferPropagateAttachments(pixelBuffer, output)
        return output
    }

    /// Same timing as `sample`, image replaced.
    static func sampleBuffer(_ sample: CMSampleBuffer, replacingImageWith pixelBuffer: CVPixelBuffer) -> CMSampleBuffer? {
        // Reuse the original format description when it still matches, so the encoder session
        // (which restarts on any format change) sees one format whether or not the bug is drawn.
        var format: CMVideoFormatDescription?
        if let original = CMSampleBufferGetFormatDescription(sample),
           CMVideoFormatDescriptionMatchesImageBuffer(original, imageBuffer: pixelBuffer) {
            format = original
        } else {
            CMVideoFormatDescriptionCreateForImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: pixelBuffer, formatDescriptionOut: &format)
        }
        guard let format else { return nil }
        var timing = CMSampleTimingInfo()
        guard CMSampleBufferGetSampleTimingInfo(sample, at: 0, timingInfoOut: &timing) == noErr else { return nil }
        var out: CMSampleBuffer?
        let status = CMSampleBufferCreateReadyWithImageBuffer(
            allocator: kCFAllocatorDefault,
            imageBuffer: pixelBuffer,
            formatDescription: format,
            sampleTiming: &timing,
            sampleBufferOut: &out
        )
        return status == noErr ? out : nil
    }

    // MARK: - Private

    private func makeOutput(width: Int, height: Int, format: OSType) -> CVPixelBuffer? {
        if pool == nil || poolWidth != width || poolHeight != height || poolFormat != format {
            let attributes: [CFString: Any] = [
                kCVPixelBufferWidthKey: width,
                kCVPixelBufferHeightKey: height,
                kCVPixelBufferPixelFormatTypeKey: format,
                kCVPixelBufferIOSurfacePropertiesKey: [CFString: Any](),
            ]
            var newPool: CVPixelBufferPool?
            CVPixelBufferPoolCreate(kCFAllocatorDefault, nil, attributes as CFDictionary, &newPool)
            pool = newPool
            poolWidth = width
            poolHeight = height
            poolFormat = format
        }
        guard let pool else { return nil }
        var buffer: CVPixelBuffer?
        guard CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &buffer) == kCVReturnSuccess else { return nil }
        return buffer
    }

    /// The panel image, redrawn only when the bug or the frame width changes.
    private func bugImage(_ bug: ScoreBug, frameWidth: Int) -> CIImage? {
        if bug == cachedBug, frameWidth == cachedWidth, let cachedImage {
            return cachedImage
        }
        guard let cgImage = drawPanel(bug.text, frameWidth: frameWidth) else { return nil }
        let image = CIImage(cgImage: cgImage)
        cachedBug = bug
        cachedWidth = frameWidth
        cachedImage = image
        return image
    }

    private func drawPanel(_ text: String, frameWidth: Int) -> CGImage? {
        let fontSize = max(14, CGFloat(frameWidth) * 0.026)
        let baseFont = CTFontCreateUIFontForLanguage(.emphasizedSystem, fontSize, nil)
            ?? CTFontCreateWithName("Helvetica-Bold" as CFString, fontSize, nil)
        let font = Self.monospacedDigits(baseFont)
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: 1),
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        var leading: CGFloat = 0
        let textWidth = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
        let padX = fontSize * 0.9
        let padY = fontSize * 0.45
        let width = Int((textWidth + padX * 2).rounded(.up))
        let height = Int((ascent + descent + padY * 2).rounded(.up))
        guard width > 0, height > 0,
              let ctx = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else { return nil }
        let rect = CGRect(x: 0, y: 0, width: width, height: height)
        let radius = CGFloat(height) / 2
        let panel = CGPath(roundedRect: rect.insetBy(dx: 1, dy: 1), cornerWidth: radius - 1, cornerHeight: radius - 1, transform: nil)
        // Glass: dark translucent fill, light sheen on the top half, hairline border.
        ctx.addPath(panel)
        ctx.setFillColor(CGColor(gray: 0.08, alpha: 0.55))
        ctx.fillPath()
        ctx.saveGState()
        ctx.addPath(panel)
        ctx.clip()
        ctx.setFillColor(CGColor(gray: 1, alpha: 0.10))
        ctx.fill(CGRect(x: 0, y: CGFloat(height) / 2, width: CGFloat(width), height: CGFloat(height) / 2))
        ctx.restoreGState()
        ctx.addPath(panel)
        ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.35))
        ctx.setLineWidth(max(1, fontSize * 0.05))
        ctx.strokePath()
        ctx.textPosition = CGPoint(x: padX, y: padY + descent)
        CTLineDraw(line, ctx)
        return ctx.makeImage()
    }

    private static func monospacedDigits(_ font: CTFont) -> CTFont {
        let feature: [CFString: Any] = [
            kCTFontFeatureTypeIdentifierKey: kNumberSpacingType,
            kCTFontFeatureSelectorIdentifierKey: kMonospacedNumbersSelector,
        ]
        let descriptor = CTFontDescriptorCreateWithAttributes([kCTFontFeatureSettingsAttribute: [feature]] as CFDictionary)
        return CTFontCreateCopyWithAttributes(font, 0, nil, descriptor)
    }
}
