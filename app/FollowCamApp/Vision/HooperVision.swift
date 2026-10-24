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
        // Neural engine (and CPU): keeps the GPU free for the recorder and the stream encoder.
        config.computeUnits = .cpuAndNeuralEngine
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
        // One bulk conversion (the output is float16); indexing with NSNumber per value cost ~2 ms.
        let values = MLShapedArray<Float>(converting: array).scalars
        return Detection.decode(values, rows: rows, inputWidth: DetectorConfig.inputWidth,
                                inputHeight: DetectorConfig.inputHeight, thresholds: DetectorConfig.thresholds)
    }
}
