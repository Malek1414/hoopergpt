import CoreML
import QuartzCore
import Vision

/// Runs the HooperGPT detector (app/Models/HooperDetector.mlpackage, from `make app-model`) on a
/// frame. The model is gitignored like the other weights: without it `load()` returns nil and the
/// app keeps Vision's tap-to-track and generic person rings.
final class HooperVision {
    private let request: VNCoreMLRequest
    /// Last inference time, for the on-screen readout. Written on the vision queue.
    private(set) var lastMillis: Double = 0

    static func load() -> HooperVision? {
        guard let url = Bundle.main.url(forResource: DetectorConfig.modelName, withExtension: "mlmodelc") else {
            return nil
        }
        let config = MLModelConfiguration()
        config.computeUnits = .all
        guard let model = try? MLModel(contentsOf: url, configuration: config),
              let vn = try? VNCoreMLModel(for: model) else { return nil }
        return HooperVision(model: vn)
    }

    private init(model: VNCoreMLModel) {
        request = VNCoreMLRequest(model: model)
        // Portrait 1080x1920 into the 736x1280 input is a 2% stretch: the export matches the camera.
        request.imageCropAndScaleOption = .scaleFill
    }

    /// Call on the vision queue only.
    func detect(in pixelBuffer: CVPixelBuffer) -> [Detection] {
        let start = CACurrentMediaTime()
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer)
        guard (try? handler.perform([request])) != nil,
              let obs = request.results?.first as? VNCoreMLFeatureValueObservation,
              let array = obs.featureValue.multiArrayValue,
              array.shape.count == 3, array.shape[2].intValue == 6 else { return [] }
        lastMillis = (CACurrentMediaTime() - start) * 1000
        let rows = array.shape[1].intValue
        var values = [Float](repeating: 0, count: rows * 6)
        for r in 0..<rows {
            for c in 0..<6 {
                values[r * 6 + c] = array[[0, r, c] as [NSNumber]].floatValue
            }
        }
        return Detection.decode(values, rows: rows, inputWidth: DetectorConfig.inputWidth,
                                inputHeight: DetectorConfig.inputHeight, thresholds: DetectorConfig.thresholds)
    }
}
