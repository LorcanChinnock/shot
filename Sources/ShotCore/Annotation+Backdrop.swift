import CoreGraphics
import Foundation

extension Annotation {
    static let redactionBlurReachPerRadius: CGFloat = 4
    static let spotlightBlurReachPerRadius: CGFloat = 3

    func backdropReach(base: CGImage) -> CGFloat? {
        switch kind {
        case .pixelate:
            AnnotationRenderer.redactionSize(self, base: base)
        case .blur:
            AnnotationRenderer.redactionSize(self, base: base) * Self.redactionBlurReachPerRadius
        case let .spotlight(_, style):
            style.effect == .blur ? style.blurRadius(forImageLength: AnnotationRenderer.longerSide(of: base)) * Self.spotlightBlurReachPerRadius : 0
        case .arrow, .line, .shape, .highlight, .text, .counter, .note, .freehand, .marker, .image:
            nil
        }
    }
}
