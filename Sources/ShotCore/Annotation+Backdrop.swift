import CoreGraphics
import Foundation

extension Annotation {
    func backdropReach(base: CGImage) -> CGFloat? {
        switch kind {
        case .pixelate:
            AnnotationRenderer.redactionSize(self, base: base)
        case .blur:
            AnnotationRenderer.redactionSize(self, base: base) * 4
        case let .spotlight(_, style):
            style.effect == .blur ? style.blurRadius(forImageLength: AnnotationRenderer.longerSide(of: base)) * 3 : 0
        case .arrow, .line, .shape, .highlight, .text, .counter, .note, .freehand, .marker, .image:
            nil
        }
    }
}
