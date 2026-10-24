import CoreML
import QuartzCore
import Vision

/// Runs the HooperGPT detector (app/Models/HooperDetector.mlpackage, from `make app-model`) on a
/// frame. The model is gitignored like the other weights: without it `load()` returns nil and the
/// app keeps Vision's tap-to-track and generic person rings.
///
/// Two exports of the same weights: portrait (736 x 1280) and, when built in, landscape
/// (1280 x 736, `HooperDetectorLandscape`). Each frame goes to the one matching its shape, so a
/// landscape clip is not squeezed into the portrait input.
final class HooperVision {
    private struct Model {
        let request: VNCoreMLRequest
        let size: CGSize   // model input, pixels
    }

    private let portrait: Model
    private let landscape: Model?
    /// Last inference time, for the on-screen readout. Written on the vision queue.
    private(set) var lastMillis: Double = 0

    var hasLandscape: Bool { landscape != nil }

    static func load() -> HooperVision? {
        guard let p = model(named: DetectorConfig.modelName) else { return nil }
        return HooperVision(portrait: p, landscape: model(named: DetectorConfig.modelName + "Landscape"))
    }

    private static func model(named name: String) -> Model? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "mlmodelc") else { return nil }
        let config = MLModelConfiguration()
        #if targetEnvironment(simulator)
        config.computeUnits = .all   // no neural engine in the simulator; the Mac's GPU keeps up
        #else
        // Neural engine (and CPU): keeps the GPU free for the recorder and the stream encoder.
        config.computeUnits = .cpuAndNeuralEngine
        #endif
        guard let ml = try? MLModel(contentsOf: url, configuration: config),
              let vn = try? VNCoreMLModel(for: ml) else { return nil }
        let image = ml.modelDescription.inputDescriptionsByName.values.compactMap(\.imageConstraint).first
        let size = image.map { CGSize(width: $0.pixelsWide, height: $0.pixelsHigh) }
            ?? CGSize(width: CGFloat(DetectorConfig.inputWidth), height: CGFloat(DetectorConfig.inputHeight))
        let request = VNCoreMLRequest(model: vn)
        // The export's aspect matches the frame's (9:16 or 16:9): scaleFill is a ~2% stretch.
        request.imageCropAndScaleOption = .scaleFill
        return Model(request: request, size: size)
    }

    private init(portrait: Model, landscape: Model?) {
        self.portrait = portrait
        self.landscape = landscape
    }

    /// Call on the vision queue only.
    func detect(in pixelBuffer: CVPixelBuffer) -> [Detection] {
        let wide = CVPixelBufferGetWidth(pixelBuffer) > CVPixelBufferGetHeight(pixelBuffer)
        let m = wide ? (landscape ?? portrait) : portrait
        let start = CACurrentMediaTime()
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer)
        guard (try? handler.perform([m.request])) != nil,
              let obs = m.request.results?.first as? VNCoreMLFeatureValueObservation,
              let array = obs.featureValue.multiArrayValue,
              array.shape.count == 3, array.shape[2].intValue == 6 else { return [] }
        lastMillis = (CACurrentMediaTime() - start) * 1000
        let rows = array.shape[1].intValue
        // One bulk conversion (the output is float16); indexing with NSNumber per value cost ~2 ms.
        let values = MLShapedArray<Float>(converting: array).scalars
        return Detection.decode(values, rows: rows, inputWidth: Float(m.size.width),
                                inputHeight: Float(m.size.height), thresholds: DetectorConfig.thresholds)
    }
}
