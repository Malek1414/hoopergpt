import CoreImage
import UIKit
import XCTest
@testable import FollowCam

/// The real model through Vision, on a held-out court frame cropped to the phone's portrait view
/// (rf_basketball test image, never trained on). Skips when app/Models/HooperDetector.mlpackage
/// was not built in, since the model is gitignored.
final class HooperVisionTests: XCTestCase {
    func testTheBundledDetectorFindsPlayersOnACourtFrame() throws {
        guard let vision = HooperVision.load() else {
            throw XCTSkip("no HooperDetector in the app bundle (make app-model)")
        }
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "court_portrait", withExtension: "jpg"))
        let image = try XCTUnwrap(CIImage(contentsOf: url))
        var buffer: CVPixelBuffer?
        CVPixelBufferCreate(nil, Int(image.extent.width), Int(image.extent.height),
                            kCVPixelFormatType_32BGRA, nil, &buffer)
        let pixels = try XCTUnwrap(buffer)
        CIContext().render(image, to: pixels)

        let found = vision.detect(in: pixels)
        XCTAssertGreaterThan(found.filter { $0.cls == .player }.count, 0, "\(found)")
        for d in found {   // Vision-normalized boxes inside the frame
            XCTAssertTrue(CGRect(x: 0, y: 0, width: 1, height: 1).insetBy(dx: -1e-6, dy: -1e-6).contains(d.box))
        }
        print("HooperVision on court_portrait.jpg: \(found.count) detections, "
              + "\(found.filter { $0.cls == .ball }.count) ball, \(Int(vision.lastMillis)) ms")
    }
}
