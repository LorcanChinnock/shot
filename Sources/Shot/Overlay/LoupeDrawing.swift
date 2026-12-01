import AppKit
import ShotCore

@MainActor
enum LoupeDrawing {
    static let gridColor = NSColor(white: 0.5, alpha: 0.3)

    static func draw(
        _ image: CGImage, around pixel: (x: Int, y: Int), in loupe: CGRect, cell: CGFloat, outset: CGFloat, shadowOpacity: CGFloat,
        hairline: CGFloat, context ctx: CGContext, overPixels drawOverPixels: () -> Void
    ) {
        ctx.saveGState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(shadowOpacity)
        shadow.shadowOffset = NSSize(width: 0, height: -12)
        shadow.shadowBlurRadius = 14
        shadow.set()
        ctx.setFillColor(Theme.inkNS.cgColor)
        ctx.fillEllipse(in: loupe.insetBy(dx: -outset, dy: -outset))
        ctx.restoreGState()
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: loupe.insetBy(dx: -3, dy: -3))

        ctx.saveGState()
        ctx.addEllipse(in: loupe)
        ctx.clip()
        ctx.setFillColor(NSColor.black.cgColor)
        ctx.fill(loupe)
        let imageSize = CGSize(width: image.width, height: image.height)
        if let placed = Loupe.destination(of: Loupe.source(around: pixel), imageSize: imageSize, in: loupe),
           let crop = image.cropping(to: placed.crop) {
            ctx.interpolationQuality = .none
            ctx.draw(crop, in: placed.rect)
        }
        ctx.setFillColor(gridColor.cgColor)
        let side = loupe.width
        for step in 1..<Loupe.cells {
            let offset = CGFloat(step) * cell
            ctx.fill(CGRect(x: loupe.minX + offset - hairline / 2, y: loupe.minY, width: hairline, height: side))
            ctx.fill(CGRect(x: loupe.minX, y: loupe.minY + offset - hairline / 2, width: side, height: hairline))
        }
        drawOverPixels()
        ctx.restoreGState()
    }
}
