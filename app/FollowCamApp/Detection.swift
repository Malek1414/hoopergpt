import CoreGraphics

/// The four classes the HooperGPT detector was trained on (ml/spark/classes.yaml, same order).
enum HooperClass: Int, CaseIterable {
    case player = 0, ball, hoop, referee
}

struct Detection: Equatable {
    let cls: HooperClass
    let confidence: Float
    /// Vision-normalized, origin bottom-left, y up: the same space as SubjectTracker and PlayerRings.
    let box: CGRect

    /// Rows of YOLO26's NMS-free head, six floats each: x1, y1, x2, y2 in model-input pixels
    /// (origin top-left), score, class. Rows under their class's threshold are dropped; the rest
    /// come back highest confidence first.
    static func decode(_ values: [Float], rows: Int, inputWidth: Float, inputHeight: Float,
                       thresholds: [HooperClass: Float]) -> [Detection] {
        var out: [Detection] = []
        for r in 0..<min(rows, values.count / 6) {
            let v = values[(r * 6)..<(r * 6 + 6)].map { $0 }
            guard let cls = HooperClass(rawValue: Int(v[5].rounded())),
                  v[4] >= (thresholds[cls] ?? 1) else { continue }
            let x1 = CGFloat(max(0, min(1, v[0] / inputWidth))), x2 = CGFloat(max(0, min(1, v[2] / inputWidth)))
            let y1 = CGFloat(max(0, min(1, v[1] / inputHeight))), y2 = CGFloat(max(0, min(1, v[3] / inputHeight)))
            guard x2 > x1, y2 > y1 else { continue }
            out.append(Detection(cls: cls, confidence: v[4],
                                 box: CGRect(x: x1, y: 1 - y2, width: x2 - x1, height: y2 - y1)))
        }
        return out.sorted { $0.confidence > $1.confidence }
    }
}
