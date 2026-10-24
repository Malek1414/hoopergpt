import CoreGraphics

/// Maps between Vision space (normalized, origin bottom-left, y up) and the points of a full-screen
/// view that shows the frame with aspect fill, centred — what `AVLayerVideoGravity.resizeAspectFill`
/// does. Drawing and taps both go through here, so a box and the finger agree on where things are.
///
/// Example: a 1080 x 1920 frame on a 393 x 852 pt iPhone 16 screen is scaled by 852/1920 to
/// 479.25 pt wide, so 43.1 pt is cut off on each side. Mapping a box with the view's width instead
/// put a player at the right edge about 40 pt to the left of where they were.
struct ViewMapping: Equatable {
    let imageSize: CGSize
    let viewSize: CGSize
    /// Aspect fit instead of fill: the whole frame shows, with bars (used for video clips).
    var fit = false

    private var scale: CGFloat {
        guard imageSize.width > 0, imageSize.height > 0 else { return 1 }
        let sx = viewSize.width / imageSize.width, sy = viewSize.height / imageSize.height
        return fit ? min(sx, sy) : max(sx, sy)
    }

    /// The displayed frame in view points; larger than the view on the cropped axis.
    private var shown: CGRect {
        let w = imageSize.width * scale, h = imageSize.height * scale
        return CGRect(x: (viewSize.width - w) / 2, y: (viewSize.height - h) / 2, width: w, height: h)
    }

    func viewPoint(fromVision p: CGPoint) -> CGPoint {
        let s = shown
        return CGPoint(x: s.minX + p.x * s.width, y: s.minY + (1 - p.y) * s.height)
    }

    func viewRect(fromVision r: CGRect) -> CGRect {
        let s = shown
        return CGRect(x: s.minX + r.minX * s.width, y: s.minY + (1 - r.maxY) * s.height,
                      width: r.width * s.width, height: r.height * s.height)
    }

    func visionPoint(fromView p: CGPoint) -> CGPoint {
        let s = shown
        guard s.width > 0, s.height > 0 else { return .zero }
        return CGPoint(x: (p.x - s.minX) / s.width, y: 1 - (p.y - s.minY) / s.height)
    }
}
