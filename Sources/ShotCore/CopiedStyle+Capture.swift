import CoreGraphics
import Foundation

public extension CopiedStyle {
    func styledCapture(_ image: CGImage, scale: CGFloat, background: RGBA?, windowShadow: Bool = false, desktopPicture: CGImage? = nil) -> CGImage? {
        var doc = EditorDocument(base: image, background: background)
        doc.hasWindowShadow = windowShadow
        doc.desktopPicture = desktopPicture
        doc.applyNewCaptureStyle(self, scale: scale, margin: 0)
        guard !doc.drawnCaptureStyle.isEmpty || doc.drawnCaptureCornerRadius > 0 || canvas != nil else {
            return nil
        }
        return AnnotationRenderer.flatten(doc)
    }
}

public extension EditorDocument {
    mutating func applyNewCaptureStyle(_ style: CopiedStyle, scale: CGFloat, margin: CGFloat) {
        pasteStyle(style, to: [.capture], scale: scale, margin: margin)
        if let canvas = style.canvas {
            applyCanvas(canvas, scale: scale)
        }
    }
}
