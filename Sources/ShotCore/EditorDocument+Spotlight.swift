import CoreGraphics
import Foundation

extension EditorDocument {
    private func spotlightDimParts() -> (below: [CGRect], image: CGPath, lit: [CGPath])? {
        var lit: [CGPath] = []
        var hasSpotlight = false
        var isAboveDim = false
        var below: [CGRect] = []
        for annotation in annotations where !annotation.isHidden {
            guard case let .spotlight(rect, style) = annotation.kind else {
                if !isAboveDim, case let painted = annotation.paintedBounds, !painted.isNull {
                    below.append(painted)
                }
                continue
            }
            isAboveDim = true
            guard !rect.isEmpty else {
                continue
            }
            hasSpotlight = true
            guard style.softEdge == 0 else {
                continue
            }
            lit.append(style.shape.path(in: rect, cornerRadius: annotation.cornerRadius))
        }
        guard hasSpotlight else {
            return nil
        }
        return (below, CGPath(roundedRect: captureRect, cornerWidth: clampedCaptureCornerRadius, cornerHeight: clampedCaptureCornerRadius, transform: nil), lit)
    }

    public var spotlightDimPath: CGPath? {
        guard let parts = spotlightDimParts() else {
            return nil
        }
        let below = CGMutablePath()
        for rect in parts.below {
            below.addRect(rect)
        }
        let image = parts.image
        let dimmable = below.isEmpty ? image : below.union(image)
        let lit = parts.lit.reduce(nil as CGPath?) { lit, shape in lit?.union(shape) ?? shape }
        return lit.map { dimmable.subtracting($0) } ?? dimmable
    }
}
