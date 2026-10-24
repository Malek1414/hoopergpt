import CoreGraphics
import CoreImage
import CoreVideo
import Foundation
import Vision

/// Jersey-number OCR on the torso of a player box (vision/numbers/read.py, Vision instead of EasyOCR).
enum JerseyReader {
    static let maxSide: CGFloat = 256
    static let minConfidence: Float = 0.4
    private static let context = CIContext(options: [.cacheIntermediates: false])

    /// Torso = rows 15-60% from the TOP of the box. Vision space (origin bottom-left): y from
    /// maxY-0.60h to maxY-0.15h, full width.
    static func torsoRect(of box: CGRect) -> CGRect {
        CGRect(x: box.minX, y: box.maxY - 0.60 * box.height, width: box.width, height: 0.45 * box.height)
    }

    /// OCR the torso of `box` (Vision space) in an upright pixel buffer. Returns raw reads that are
    /// 1-2 digit numbers (0-99) with confidence >= 0.4.
    static func read(_ pixelBuffer: CVPixelBuffer, box: CGRect) -> [(text: String, confidence: Float)] {
        let image = CIImage(cvPixelBuffer: pixelBuffer)
        let ext = image.extent
        let t = torsoRect(of: box)
        // CIImage and Vision share the bottom-left origin.
        let crop = CGRect(x: ext.minX + t.minX * ext.width, y: ext.minY + t.minY * ext.height,
                          width: t.width * ext.width, height: t.height * ext.height).integral.intersection(ext)
        guard !crop.isNull, crop.width >= 8, crop.height >= 8 else { return [] }
        let s = maxSide / max(crop.width, crop.height)
        let out = CGRect(x: 0, y: 0, width: (crop.width * s).rounded(), height: (crop.height * s).rounded())
        let scaled = image.cropped(to: crop)
            .transformed(by: CGAffineTransform(translationX: -crop.minX, y: -crop.minY))
            .clampedToExtent()
            .applyingFilter("CILanczosScaleTransform", parameters: [kCIInputScaleKey: s, kCIInputAspectRatioKey: 1.0])
            .cropped(to: out)
        guard let cg = context.createCGImage(scaled, from: out) else { return [] }

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        do {
            try VNImageRequestHandler(cgImage: cg, orientation: .up, options: [:]).perform([request])
        } catch {
            return []
        }
        var reads: [(text: String, confidence: Float)] = []
        for obs in request.results ?? [] {
            // the best candidate of each text box that is a 1-2 digit number
            for cand in obs.topCandidates(3) {
                let text = cand.string.trimmingCharacters(in: .whitespacesAndNewlines)
                if (1...2).contains(text.count), text.allSatisfy({ ("0"..."9").contains($0) }),
                   cand.confidence >= minConfidence {
                    reads.append((text, cand.confidence))
                    break
                }
            }
        }
        return reads
    }
}
