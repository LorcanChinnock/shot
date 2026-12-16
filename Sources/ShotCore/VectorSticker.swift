import CoreGraphics
import Foundation

enum VectorSticker {
    private static let probeSide: CGFloat = 1024

    static func isPDF(_ data: Data) -> Bool {
        data.starts(with: Data("%PDF".utf8))
    }

    static func page(of data: Data) -> CGPDFPage? {
        guard let provider = CGDataProvider(data: data as CFData), let document = CGPDFDocument(provider), document.isUnlocked else {
            return nil
        }
        return document.page(at: 1)
    }

    static func draw(_ data: Data, in square: CGRect, ctx: CGContext) -> Bool {
        guard let page = page(of: data) else {
            return false
        }
        let box = page.getBoxRect(.mediaBox)
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x: square.minX, y: square.maxY)
        ctx.scaleBy(x: square.width / box.width, y: -square.height / box.height)
        ctx.translateBy(x: -box.minX, y: -box.minY)
        ctx.drawPDFPage(page)
        return true
    }

    static func prepared(_ data: Data) -> Data? {
        guard let page = page(of: data) else {
            return nil
        }
        let crop = page.getBoxRect(.cropBox)
        let sideways = page.rotationAngle % 180 != 0
        let shown = CGSize(width: sideways ? crop.height : crop.width, height: sideways ? crop.width : crop.height)
        guard shown.width > 0, shown.height > 0, let visible = visibleRect(of: page, shown: shown) else {
            return nil
        }
        let side = CGFloat(StickerLibrary.maxSide)
        let fit = side / max(visible.width, visible.height)
        let output = NSMutableData()
        var mediaBox = CGRect(x: 0, y: 0, width: side, height: side)
        guard let consumer = CGDataConsumer(data: output), let ctx = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
            return nil
        }
        ctx.beginPDFPage(nil)
        ctx.translateBy(x: (side - visible.width * fit) / 2, y: (side - visible.height * fit) / 2)
        ctx.scaleBy(x: fit, y: fit)
        ctx.translateBy(x: -visible.minX, y: -visible.minY)
        ctx.clip(to: visible)
        draw(page, shown: shown, ctx: ctx)
        ctx.endPDFPage()
        ctx.closePDF()
        return output as Data
    }

    private static func draw(_ page: CGPDFPage, shown: CGSize, ctx: CGContext) {
        ctx.concatenate(page.getDrawingTransform(.cropBox, rect: CGRect(origin: .zero, size: shown), rotate: 0, preserveAspectRatio: true))
        ctx.clip(to: page.getBoxRect(.cropBox))
        ctx.drawPDFPage(page)
    }

    private static func visibleRect(of page: CGPDFPage, shown: CGSize) -> CGRect? {
        let scale = probeSide / max(shown.width, shown.height)
        let width = max(1, Int((shown.width * scale).rounded(.up))), height = max(1, Int((shown.height * scale).rounded(.up)))
        guard let ctx = CGContext.bitmap(width: width, height: height, format: .sRGB) else {
            return nil
        }
        ctx.scaleBy(x: scale, y: scale)
        draw(page, shown: shown, ctx: ctx)
        guard let found = ctx.makeBitmap()?.visibleBounds else {
            return nil
        }
        return CGRect(x: found.minX / scale, y: (CGFloat(height) - found.maxY) / scale, width: found.width / scale, height: found.height / scale)
    }
}
