import CoreGraphics
import Foundation

public enum AnnotationRenderer {
    static let cache = RenderCache()

    public static func releaseCaches() {
        cache.removeAll()
        EditorDocument.forgetCaptureTransparency()
    }

    public static func render(_ doc: EditorDocument, into ctx: CGContext) {
        renderLayers(doc, into: ctx, shadowBackground: doc.background)
        cache.sweep()
    }

    static func renderLayers(_ doc: EditorDocument, into ctx: CGContext, shadowBackground: RGBA?, canvas exact: CGRect? = nil) {
        var doc = doc
        doc.annotations.removeAll(where: \.isHidden)
        if exact != nil {
            doc.resetCrop()
        }
        let canvas = exact ?? doc.canvasRect
        ctx.saveGState()
        ctx.translateBy(x: 0, y: canvas.height)
        ctx.scaleBy(x: 1, y: -1)
        ctx.translateBy(x: -canvas.minX, y: -canvas.minY)
        ctx.clip(to: canvas)
        if let background = doc.background {
            ctx.setFillColor(background.cgColor)
            ctx.fill(canvas)
        }
        if let fill = doc.backgroundFill {
            drawFill(fill, desktopPicture: doc.desktopPicture, in: canvas, ctx: ctx)
        }
        let dim = doc.spotlightDimPath
        if dim != nil {
            ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        }
        let look = CaptureLook(cornerRadius: doc.drawnCaptureCornerRadius, style: doc.drawnCaptureStyle, background: shadowBackground)
        if !doc.captureRect.isEmpty {
            drawImage(doc.capturePicture, in: doc.captureRect, cornerRadius: doc.clampedCaptureCornerRadius, style: doc.drawnCaptureStyle, shadowBackground: shadowBackground, ctx: ctx)
        }
        ctx.saveGState()
        if let crop = doc.visibleCrop {
            ctx.clip(to: crop)
        }
        let dimIndex = doc.annotations.firstIndex { if case .spotlight = $0.kind { true } else { false } }
        for (index, annotation) in doc.annotations.enumerated() {
            if index == dimIndex, let dim, let style = doc.spotlightStyle {
                let reach = annotation.backdropReach(base: doc.base) ?? 0
                let read = canvas.insetBy(dx: -reach, dy: -reach)
                drawSpotlightDim(dim, style: style, softSpotlights: doc.softSpotlights, base: doc.base, below: doc.annotations[..<index], look: look, reading: read, in: ctx)
            }
            draw(annotation, base: doc.base, over: doc.annotations[..<index], look: look, in: ctx)
        }
        ctx.restoreGState()
        if dim != nil {
            ctx.endTransparencyLayer()
        }
        ctx.restoreGState()
    }

    static func drawFill(_ fill: BackgroundFill, desktopPicture: CGImage?, in canvas: CGRect, ctx: CGContext) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.clip(to: canvas)
        if fill == .desktop, let picture = desktopPicture, picture.width > 0, picture.height > 0 {
            let size = CGSize(width: picture.width, height: picture.height)
            let scale = max(canvas.width / size.width, canvas.height / size.height)
            let drawn = CGSize(width: size.width * scale, height: size.height * scale)
            let rect = CGRect(x: canvas.midX - drawn.width / 2, y: canvas.midY - drawn.height / 2, width: drawn.width, height: drawn.height)
            ctx.translateBy(x: 0, y: rect.minY + rect.maxY)
            ctx.scaleBy(x: 1, y: -1)
            ctx.interpolationQuality = .high
            ctx.draw(picture, in: rect)
            return
        }
        let (start, end) = fill.colors
        guard let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [start.cgColor, end.cgColor] as CFArray, locations: [0, 1]) else {
            return
        }
        let to = fill.isVertical ? CGPoint(x: canvas.minX, y: canvas.maxY) : CGPoint(x: canvas.maxX, y: canvas.maxY)
        ctx.drawLinearGradient(gradient, start: CGPoint(x: canvas.minX, y: canvas.minY), end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    private static func drawSpotlightDim(
        _ dim: CGPath, style: SpotlightStyle, softSpotlights: [(rect: CGRect, style: SpotlightStyle, cornerRadius: CGFloat?)],
        base: CGImage, below: ArraySlice<Annotation>, look: CaptureLook, reading read: CGRect, in ctx: CGContext
    ) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        let area = dim.boundingBoxOfPath.integral
        let spotlights = softSpotlights.map { SoftSpotlight(rect: $0.rect, style: $0.style, cornerRadius: $0.cornerRadius) }
        if !spotlights.isEmpty, let mask = softSpotlightMask(spotlights, in: area) {
            ctx.clip(to: area, mask: mask)
        }
        switch style.effect {
        case .darken:
            ctx.setBlendMode(.sourceAtop)
            ctx.setFillColor(RGBA(0, 0, 0, style.dimAlpha).cgColor)
            ctx.fill(dim)
        case .blur:
            let radius = style.blurRadius(forImageLength: longerSide(of: base))
            let area = dim.boundingBoxOfPath.intersection(read)
            guard !area.isEmpty else {
                return
            }
            let backdrop = Backdrop(base, below: below, around: area, outset: 0, look: look)
            let blurred = cache.value(for: .dimBlur(backdrop, radius: radius)) {
                let source = backdrop.draw()
                return CoreImageEffects.blurred(source.image, radius: radius).map { ($0, CGRect(origin: source.origin, size: CGSize(width: $0.width, height: $0.height))) }
            }
            guard let blurred else {
                return
            }
            ctx.clip(to: dim)
            drawUpright(blurred.image, in: blurred.frame, ctx: ctx)
        }
    }

    private static func softSpotlightMask(_ spotlights: [SoftSpotlight], in area: CGRect) -> CGImage? {
        cache.value(for: .softSpotlightMask(spotlights, area: area)) {
            drawSoftSpotlightMask(spotlights, in: area).map { ($0, area) }
        }?.image
    }

    private static func drawSoftSpotlightMask(_ spotlights: [SoftSpotlight], in area: CGRect) -> CGImage? {
        let sharpest = spotlights.map { $0.style.softEdgeRadius(in: $0.rect) }.min() ?? 0
        let scale = min(1, 8 / sharpest)
        let size = CGSize(width: ceil(area.width * scale), height: ceil(area.height * scale))
        guard let ctx = CGContext.bitmap(width: Int(size.width), height: Int(size.height), format: .grey) else {
            return nil
        }
        ctx.setFillColor(RGBA(1, 1, 1).cgColor)
        ctx.fill(CGRect(origin: .zero, size: size))
        ctx.scaleBy(x: size.width / area.width, y: size.height / area.height)
        ctx.translateBy(x: -area.minX, y: -area.minY)
        ctx.interpolationQuality = .high
        ctx.setBlendMode(.darken)
        for spotlight in spotlights {
            if let lit = cache.value(for: .softSpotlight(spotlight), make: { softSpotlight(spotlight.rect, style: spotlight.style, cornerRadius: spotlight.cornerRadius) }) {
                ctx.draw(lit.image, in: lit.frame)
            }
        }
        return ctx.makeImage()
    }

    private static func softSpotlight(_ rect: CGRect, style: SpotlightStyle, cornerRadius: CGFloat?) -> (image: CGImage, frame: CGRect)? {
        let radius = style.softEdgeRadius(in: rect)
        let frame = rect.insetBy(dx: -3 * radius, dy: -3 * radius).integral
        let scale = min(1, 8 / radius)
        let extent = CGRect(x: 0, y: 0, width: ceil(frame.width * scale), height: ceil(frame.height * scale))
        guard let ctx = CGContext.bitmap(width: Int(extent.width), height: Int(extent.height), format: .grey) else {
            return nil
        }
        ctx.setFillColor(RGBA(1, 1, 1).cgColor)
        ctx.fill(extent)
        ctx.scaleBy(x: scale, y: scale)
        ctx.translateBy(x: -frame.minX, y: -frame.minY)
        ctx.setFillColor(RGBA(0, 0, 0).cgColor)
        ctx.fill(style.shape.path(in: rect, cornerRadius: cornerRadius))
        guard let shape = ctx.makeImage() else {
            return nil
        }
        guard let blurred = CoreImageEffects.blurredMask(shape, radius: radius * scale) else {
            return nil
        }
        return (blurred, CGRect(x: frame.minX, y: frame.minY, width: extent.width / scale, height: extent.height / scale))
    }

    public static func flatten(_ doc: EditorDocument) -> CGImage? {
        let size = doc.exportSize
        guard let ctx = CGContext.bitmap(width: Int(size.width), height: Int(size.height), format: .matching(doc.base)) else {
            return nil
        }
        ctx.interpolationQuality = .high
        render(doc, into: ctx)
        return ctx.makeImage()
    }

    public static func draw(_ annotation: Annotation, base: CGImage, over below: ArraySlice<Annotation> = [], background: RGBA? = nil, in ctx: CGContext) {
        draw(annotation, base: base, over: below, look: CaptureLook(background: background), in: ctx)
    }

    static func draw(_ annotation: Annotation, base: CGImage, over below: ArraySlice<Annotation>, look: CaptureLook, in ctx: CGContext) {
        if let shadow = annotation.style.shadow, let kind = annotation.styleKind, kind != .image {
            let color = shadow.color(background: look.background, object: annotation.color)
            drawCachedShadow(shadow, color: color, of: annotation.bounds, area: annotation.paintedBounds, caster: .annotation(annotation), ctx: ctx) {
                drawPlain(annotation, base: base, over: below, look: look, in: $0)
            }
        }
        drawPlain(annotation, base: base, over: below, look: look, in: ctx)
    }

    private static func stroke(_ path: CGPath, dash: LineDash, width: CGFloat, in ctx: CGContext) {
        guard let lengths = dash.pattern(width: width, length: LineDash.length(of: path)) else {
            ctx.stroke(path)
            return
        }
        ctx.saveGState()
        ctx.setLineDash(phase: 0, lengths: lengths)
        ctx.stroke(path)
        ctx.restoreGState()
    }

    private static func drawPlain(_ annotation: Annotation, base: CGImage, over below: ArraySlice<Annotation>, look: CaptureLook, in ctx: CGContext) {
        let color = annotation.color
        let width = annotation.lineWidth
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.setStrokeColor(color.cgColor)
        ctx.setFillColor(color.cgColor)
        ctx.setLineWidth(width)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        switch annotation.kind {
        case let .arrow(from, to):
            let control = annotation.curve?.control
            let tangentFrom = control ?? from
            let length = hypot(to.x - from.x, to.y - from.y)
            let tangentLength = hypot(to.x - tangentFrom.x, to.y - tangentFrom.y)
            guard length > 0, tangentLength > 0 else {
                return
            }
            let head = min(max(12, width * 4), length)
            let ux = (to.x - tangentFrom.x) / tangentLength, uy = (to.y - tangentFrom.y) / tangentLength
            let base = CGPoint(x: to.x - ux * head, y: to.y - uy * head)
            let half = head * 0.45
            let shaft = CGMutablePath()
            shaft.move(to: from)
            if let control {
                shaft.addQuadCurve(to: base, control: control)
            } else {
                shaft.addLine(to: base)
            }
            stroke(shaft, dash: annotation.lineDash, width: width, in: ctx)
            let tip = CGMutablePath()
            tip.move(to: to)
            tip.addLine(to: CGPoint(x: base.x - uy * half, y: base.y + ux * half))
            tip.addLine(to: CGPoint(x: base.x + uy * half, y: base.y - ux * half))
            tip.closeSubpath()
            ctx.fill(tip)
        case let .line(from, to):
            let line = CGMutablePath()
            line.move(to: from)
            if let control = annotation.curve?.control {
                line.addQuadCurve(to: to, control: control)
            } else {
                line.addLine(to: to)
            }
            stroke(line, dash: annotation.lineDash, width: width, in: ctx)
        case let .shape(shape, rect):
            let path = shape.path(in: rect, cornerRadius: annotation.cornerRadius)
            if annotation.fill == color, color.a < 1, width > 0 {
                let edge = path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 10)
                ctx.addPath(path.union(edge))
                ctx.fillPath()
                return
            }
            if let fill = annotation.fill {
                ctx.setFillColor(fill.cgColor)
                ctx.fill(path)
            }
            ctx.stroke(path)
        case let .highlight(rect):
            ctx.setBlendMode(.multiply)
            ctx.setFillColor(RGBA(1, 0.92, 0.2).cgColor)
            ctx.fill(rect)
        case .spotlight:
            break
        case let .pixelate(rect, _):
            let scale = redactionSize(annotation, base: base)
            let backdrop = Backdrop(base, below: below, around: rect, outset: annotation.backdropReach(base: base) ?? 0, look: look)
            let pixelated = cache.value(for: .pixelate(backdrop, rect: rect, scale: scale)) {
                let source = backdrop.draw()
                return pixelate(source.image, rect: rect.offsetBy(dx: -source.origin.x, dy: -source.origin.y), scale: scale).map { ($0, rect.integral) }
            }
            if let pixelated {
                drawUpright(pixelated.image, in: pixelated.frame, ctx: ctx)
            }
        case let .blur(rect, _):
            let radius = redactionSize(annotation, base: base)
            let backdrop = Backdrop(base, below: below, around: rect, outset: annotation.backdropReach(base: base) ?? 0, look: look)
            let blurred = cache.value(for: .blur(backdrop, rect: rect, radius: radius)) {
                let source = backdrop.draw()
                return blur(source.image, rect: rect.offsetBy(dx: -source.origin.x, dy: -source.origin.y), radius: radius).map { ($0, rect.integral) }
            }
            if let blurred {
                drawUpright(blurred.image, in: blurred.frame, ctx: ctx)
            }
        case let .image(image, rect):
            let shown = pixelAligned(rect)
            let picture = annotation.sticker.flatMap { stickerPicture($0, in: shown, ctx: ctx) } ?? image.cropped(annotation.imageCrop)
            drawImage(picture, in: shown, cornerRadius: annotation.imageCornerRadius, style: annotation.style, shadowBackground: look.background, turn: annotation.turn, ctx: ctx)
        case let .text(string, origin, fontSize):
            let runs = annotation.mixedRuns
            let layout = TextLayout(string: string, fontSize: fontSize, color: annotation.color, width: annotation.textWidth, runs: runs)
            func drawLines(_ lines: [CoreTextLine], outlined: Bool = false) {
                for (line, baseline) in zip(lines, layout.baselines) {
                    let x = origin.x + annotation.alignment.offset(of: line, in: layout.size.width)
                    ctx.draw(line, at: CGPoint(x: x, y: origin.y + baseline), outlined: outlined)
                }
            }
            if let box = annotation.textBox, let fill = annotation.fill {
                let radius = min(annotation.textBoxCornerRadius, box.width / 2, box.height / 2)
                ctx.saveGState()
                ctx.setFillColor(fill.cgColor)
                ctx.fill(CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil))
                ctx.restoreGState()
            }
            if let outline = annotation.style.border, outline.kind == .outline {
                ctx.saveGState()
                ctx.setLineWidth(outline.width * 2)
                ctx.setStrokeColor(outline.paint.cgColor)
                drawLines(TextLayout(string: string, fontSize: fontSize, color: outline.paint, width: annotation.textWidth, runs: runs).lines, outlined: true)
                ctx.restoreGState()
            }
            drawLines(layout.lines)
        case let .counter(number, center):
            let radius = annotation.counterRadius
            ctx.fill(CGPath(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2), transform: nil))
            let layout = TextLayout(string: "\(number)", fontSize: radius * Annotation.counterNumberSizePerRadius, color: RGBA(1, 1, 1))
            guard let line = layout.lines.first else {
                return
            }
            ctx.draw(line, at: CGPoint(x: center.x - line.width / 2, y: center.y + (line.ascent - line.descent) / 2), outlined: false)
        case let .freehand(points):
            ctx.stroke(Freehand.path(through: points))
        case let .marker(points):
            ctx.setBlendMode(.multiply)
            ctx.setAlpha(0.6)
            ctx.setLineWidth(annotation.markerWidth)
            ctx.setLineCap(.butt)
            ctx.stroke(Freehand.path(through: points))
        case .note:
            guard let layout = annotation.noteLayout else {
                return
            }
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: layout.shadowOffset), blur: layout.shadowBlur, color: RGBA(0, 0, 0, 0.3))
            let outline = annotation.calloutOutline(layout)
            ctx.setFillColor(layout.fill.cgColor)
            ctx.addPath(outline)
            ctx.fillPath()
            ctx.restoreGState()
            if let stroke = annotation.calloutStroke(layout) {
                ctx.saveGState()
                ctx.setStrokeColor(stroke.color.cgColor)
                ctx.setLineWidth(stroke.width)
                ctx.setLineJoin(.round)
                ctx.addPath(outline)
                ctx.strokePath()
                ctx.restoreGState()
            }
            let text = layout.alignedTextRect
            for (line, baseline) in zip(layout.lines, layout.baselines) {
                let x = text.minX + annotation.alignment.offset(of: line, in: text.width)
                ctx.draw(line, at: CGPoint(x: x, y: text.minY + baseline), outlined: false)
            }
        }
    }

    static func stickerPicture(_ sticker: Sticker, in rect: CGRect, ctx: CGContext) -> CGImage? {
        guard StickerArt.canDraw(sticker) else {
            return nil
        }
        return StickerArt.image(of: sticker, side: StickerArt.renderSide(for: rect, pixelScale: ctx.pixelScale))
    }

    static func drawImage(
        _ image: CGImage, in rect: CGRect, cornerRadius: CGFloat, style: ObjectStyle, shadowBackground: RGBA?, turn: CGFloat = 0, ctx: CGContext
    ) {
        let needsEdge = style.border?.kind == .hairline || style.shadow?.tint == .object
        let edge = needsEdge ? edgeColor(of: image) : nil
        func turned(_ ctx: CGContext, _ draw: () -> Void) {
            guard turn != 0 else {
                return draw()
            }
            ctx.saveGState()
            ctx.translateBy(x: rect.midX, y: rect.midY)
            ctx.rotate(by: turn)
            ctx.translateBy(x: -rect.midX, y: -rect.midY)
            draw()
            ctx.restoreGState()
        }
        func drawTurnedSilhouette(_ ctx: CGContext) {
            turned(ctx) { drawSilhouette(ctx) }
        }
        func drawSilhouette(_ ctx: CGContext) {
            if let border = style.border, border.castsShadow {
                drawBorder(border, around: image, in: rect, cornerRadius: cornerRadius, edge: edge, ctx: ctx)
            }
            ctx.saveGState()
            if cornerRadius > 0 {
                ctx.clip(to: CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil))
            }
            drawUpright(image, in: rect, ctx: ctx)
            ctx.restoreGState()
        }
        if let shadow = style.shadow {
            let color = shadow.color(background: shadowBackground, object: edge ?? RGBA(0, 0, 0))
            let caster = ShadowCaster.image(SampledImage(image: image), rect: rect, cornerRadius: cornerRadius, style: style, turn: turn)
            let area = style.paintedRect(around: rect, turn: turn)
            drawCachedShadow(shadow, color: color, of: rect.turnedBox(by: turn), area: area, caster: caster, ctx: ctx, silhouette: drawTurnedSilhouette)
        }
        drawTurnedSilhouette(ctx)
        if let border = style.border, !border.castsShadow {
            turned(ctx) { drawBorder(border, around: image, in: rect, cornerRadius: cornerRadius, edge: edge, ctx: ctx) }
        }
    }

    private static func drawBorder(_ border: Border, around image: CGImage, in rect: CGRect, cornerRadius: CGFloat, edge: RGBA?, ctx: CGContext) {
        let width = border.width
        ctx.saveGState()
        defer { ctx.restoreGState() }
        switch border.kind {
        case .hairline, .solid:
            let overlap: CGFloat = border.kind == .solid ? 0.5 : 0
            let stroke = width + overlap
            let inset = (width - overlap) / 2
            let radius = cornerRadius > 0 ? cornerRadius + inset : 0
            ctx.setStrokeColor((border.kind == .hairline ? Border.hairlineColor(edge: edge) : border.paint).cgColor)
            ctx.setLineWidth(stroke)
            ctx.stroke(CGPath(roundedRect: rect.insetBy(dx: -inset, dy: -inset), cornerWidth: radius, cornerHeight: radius, transform: nil))
        case .outline:
            guard width > 0, rect.width > 0, rect.height > 0 else {
                return
            }
            let scale = CGSize(width: rect.width / CGFloat(image.width), height: rect.height / CGFloat(image.height))
            guard let mask = outlineMask(of: image, radius: width / max(scale.width, scale.height)) else {
                return
            }
            let frame = CGRect(
                x: rect.minX + mask.frame.minX * scale.width, y: rect.minY + mask.frame.minY * scale.height,
                width: mask.frame.width * scale.width, height: mask.frame.height * scale.height
            )
            ctx.translateBy(x: 0, y: frame.maxY)
            ctx.scaleBy(x: 1, y: -1)
            let flipped = CGRect(x: frame.minX, y: 0, width: frame.width, height: frame.height)
            ctx.clip(to: flipped, mask: mask.image)
            ctx.setFillColor(border.paint.cgColor)
            ctx.fill(flipped)
        }
    }

    private static func outlineMask(of image: CGImage, radius: CGFloat) -> RenderCache.Value? {
        cache.value(for: .outlineMask(SampledImage(image: image), radius: radius)) {
            let extent = CGRect(x: 0, y: 0, width: image.width, height: image.height)
            let grown = extent.insetBy(dx: -radius.rounded(.up), dy: -radius.rounded(.up))
            return CoreImageEffects.grownMask(of: image, radius: radius).map { ($0, grown) }
        }
    }

    private static func drawCachedShadow(
        _ shadow: Shadow, color: RGBA, of rect: CGRect, area: CGRect, caster: ShadowCaster, ctx: CGContext, silhouette: (CGContext) -> Void
    ) {
        let sharpest = shadow.layers.map(\.blur).min() ?? 0
        let unit = min(1, ctx.pixelScale, sharpest > 0 ? 8 / sharpest : 1)
        let size = CGSize(width: (area.width * unit).rounded(.up), height: (area.height * unit).rounded(.up))
        guard size.width >= 1, size.height >= 1 else {
            return
        }
        let cached = cache.value(for: .shadow(caster.relative(to: area.origin), color: color, unit: unit)) {
            guard let bitmap = CGContext.bitmap(width: Int(size.width), height: Int(size.height), format: .sRGB) else {
                return nil
            }
            bitmap.translateBy(x: 0, y: size.height)
            bitmap.scaleBy(x: unit, y: -unit)
            bitmap.translateBy(x: -area.minX, y: -area.minY)
            drawShadow(shadow, color: color, of: rect, ctx: bitmap) { silhouette(bitmap) }
            return bitmap.makeImage().map { ($0, CGRect(origin: .zero, size: CGSize(width: size.width / unit, height: size.height / unit))) }
        }
        if let cached {
            drawUpright(cached.image, in: cached.frame.offsetBy(dx: area.minX, dy: area.minY), ctx: ctx)
        }
    }

    private static func drawShadow(_ shadow: Shadow, color: RGBA, of rect: CGRect, ctx: CGContext, silhouette: () -> Void) {
        let shown = ctx.boundingBoxOfClipPath
        let clear = (shown.isNull || shown.isInfinite ? rect.width : max(shown.maxX - rect.minX, rect.width)) + shadow.reach.side * 2 + 1
        for layer in shadow.layers {
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: -clear, height: layer.offset), blur: layer.blur, color: RGBA(color.r, color.g, color.b, shadow.opacity))
            ctx.beginTransparencyLayer(auxiliaryInfo: nil)
            ctx.translateBy(x: clear, y: 0)
            silhouette()
            ctx.endTransparencyLayer()
            ctx.restoreGState()
        }
    }

    static func edgeColor(of image: CGImage) -> RGBA? {
        let side = edgeSampleSide
        let sample = cache.value(for: .edgeSample(SampledImage(image: image))) {
            guard let ctx = CGContext.bitmap(width: side, height: side, format: .sRGB) else {
                return nil
            }
            ctx.interpolationQuality = .medium
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return ctx.makeImage().map { ($0, .zero) }
        }
        guard let sample, let ctx = CGContext.bitmap(width: side, height: side, format: .sRGB) else {
            return nil
        }
        ctx.draw(sample.image, in: CGRect(x: 0, y: 0, width: side, height: side))
        return ctx.makeBitmap().flatMap(edgeColor(ofSample:))
    }

    static let edgeSampleSide = 16

    static func edgeColor(ofSample bitmap: Bitmap) -> RGBA? {
        let side = edgeSampleSide
        guard bitmap.width == side, bitmap.height == side else {
            return nil
        }
        let bytes = bitmap.pixels, bytesPerRow = bitmap.bytesPerRow
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        for y in 0..<side {
            for x in 0..<side where x < 2 || y < 2 || x >= side - 2 || y >= side - 2 {
                let offset = bytes.startIndex + y * bytesPerRow + x * 4
                r += CGFloat(bytes[offset])
                g += CGFloat(bytes[offset + 1])
                b += CGFloat(bytes[offset + 2])
                a += CGFloat(bytes[offset + 3])
            }
        }
        guard a > 0 else {
            return nil
        }
        return RGBA(r / a, g / a, b / a)
    }

    static func pixelAligned(_ rect: CGRect) -> CGRect {
        CGRect(x: rect.minX.rounded(), y: rect.minY.rounded(), width: rect.width.rounded(), height: rect.height.rounded())
    }

    static func drawUpright(_ image: CGImage, in rect: CGRect, ctx: CGContext) {
        ctx.saveGState()
        ctx.translateBy(x: 0, y: rect.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(image, in: CGRect(x: rect.minX, y: 0, width: rect.width, height: rect.height))
        ctx.restoreGState()
    }

    static func pixelate(_ base: CGImage, rect: CGRect, scale: CGFloat) -> CGImage? {
        let region = CGRect(x: rect.minX, y: CGFloat(base.height) - rect.maxY, width: rect.width, height: rect.height).integral
        guard region.width >= 1, region.height >= 1 else {
            return nil
        }
        return CoreImageEffects.pixelated(base, region: region, blockSize: scale)
    }

    static func longerSide(of image: CGImage) -> CGFloat {
        CGFloat(max(image.width, image.height))
    }

    static func redactionSize(_ annotation: Annotation, base: CGImage) -> CGFloat {
        let length = longerSide(of: base)
        return Redaction.size(amount: annotation.redactionAmount(imageLength: length) ?? Redaction.defaultAmount, imageLength: length)
    }

    static func blur(_ base: CGImage, rect: CGRect, radius: CGFloat) -> CGImage? {
        let region = CGRect(x: rect.minX, y: CGFloat(base.height) - rect.maxY, width: rect.width, height: rect.height).integral
        guard region.width >= 1, region.height >= 1 else {
            return nil
        }
        return CoreImageEffects.blurredBlocks(base, region: region, radius: radius)
    }
}
