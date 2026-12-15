import CoreGraphics
import Foundation

extension Annotation {
    public static let noteTextReachPerFontSize: CGFloat = 0.25

    public var noteTextArea: CGRect? {
        guard let layout = noteLayout else {
            return nil
        }
        let text = layout.alignedTextRect
        var minX = CGFloat.infinity, maxX = -CGFloat.infinity
        for line in layout.lines where line.width - line.trailingWhitespaceWidth > 0 {
            let x = text.minX + alignment.offset(of: line, in: text.width)
            minX = min(minX, x)
            maxX = max(maxX, x + line.width - line.trailingWhitespaceWidth)
        }
        if minX > maxX {
            minX = text.minX
            maxX = text.maxX
        }
        let height = min(max(layout.textHeight, layout.lineHeight), text.height)
        let reach = layout.fontSize * Self.noteTextReachPerFontSize
        return CGRect(x: minX, y: text.minY, width: maxX - minX, height: height)
            .insetBy(dx: -reach, dy: -reach)
            .intersection(layout.frame)
    }

    public func clickEditsText(at point: CGPoint) -> Bool {
        noteTextArea?.contains(point) ?? false
    }
}
