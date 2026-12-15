import CoreGraphics
import Foundation
import Synchronization

public struct EditorDocument: @unchecked Sendable {
    public var base: CGImage {
        didSet { findWindowBody() }
    }
    public var annotations: [Annotation]
    public var contentRect: CGRect
    public var frameCrop: CGRect?
    public var isFrameCropHidden = false
    public var background: RGBA?
    public var backgroundFill: BackgroundFill?
    public var desktopPicture: CGImage?
    public var frame = CanvasFrame.none
    public var captureCornerRadius: CGFloat = 0
    public var captureStyle = ObjectStyle()
    public var hasWindowShadow = false {
        didSet { findWindowBody() }
    }
    public private(set) var windowBody: CGRect?
    public var usesWindowShadow: Bool {
        guard hasWindowShadow else {
            return false
        }
        guard let crop = frameCrop, !isFrameCropHidden, let windowBody else {
            return true
        }
        return crop.contains(windowBody)
    }

    private mutating func findWindowBody() {
        windowBody = hasWindowShadow ? WindowShadow.body(of: base) : nil
    }

    public var drawnCaptureStyle: ObjectStyle {
        usesWindowShadow ? ObjectStyle() : captureStyle
    }

    public var drawnCaptureCornerRadius: CGFloat {
        usesWindowShadow ? 0 : captureCornerRadius
    }

    public init(base: CGImage, annotations: [Annotation] = [], canvasRect: CGRect? = nil, background: RGBA? = nil) {
        self.base = base
        self.annotations = annotations
        let full = CGRect(x: 0, y: 0, width: base.width, height: base.height)
        if let canvasRect, !canvasRect.contains(full), !canvasRect.isEmpty {
            contentRect = canvasRect.union(full)
            frameCrop = canvasRect
        } else {
            contentRect = canvasRect ?? full
        }
        self.background = background
    }

    public var fullRect: CGRect { CGRect(x: 0, y: 0, width: base.width, height: base.height) }
    public var visibleCrop: CGRect? { isFrameCropHidden ? nil : frameCrop }
    public var captureRect: CGRect {
        guard let crop = visibleCrop else {
            return fullRect
        }
        let shown = fullRect.intersection(crop)
        return shown.isNull ? .zero : shown
    }

    public var canvasRect: CGRect {
        guard let crop = visibleCrop else {
            return frame.framing(contentRect, image: fullRect)
        }
        let shown = captureRect
        guard !shown.isEmpty else {
            return frame.framing(crop, image: crop)
        }
        return frame.framing(crop.union(drawnCaptureStyle.paintedRect(around: shown)).integral, image: shown)
    }
    public var exportSize: CGSize { canvasRect.size }
    public var hasPadding: Bool { !fullRect.contains(canvasRect) }

    public static func defaultBackground(for format: ImageFormat) -> RGBA? {
        format == .jpeg ? RGBA(1, 1, 1) : nil
    }

    public mutating func crop(to rect: CGRect) {
        var kept = rect.integral.intersection(contentRect)
        if hasWindowShadow, let windowBody, !kept.isNull, !kept.contains(windowBody) {
            kept = kept.intersection(windowBody)
        }
        guard !kept.isNull, kept.width >= 1, kept.height >= 1 else {
            return
        }
        frameCrop = kept == contentRect ? nil : kept
        isFrameCropHidden = false
    }

    public mutating func resetCrop() {
        frameCrop = nil
        isFrameCropHidden = false
    }

    private mutating func clampCrop() {
        guard let crop = frameCrop else {
            return
        }
        let kept = crop.intersection(contentRect)
        if kept.isNull || kept.width < 1 || kept.height < 1 || kept == contentRect {
            resetCrop()
        } else {
            frameCrop = kept
        }
    }

    public mutating func grow(toFit annotation: Annotation, margin: CGFloat) {
        if case .spotlight = annotation.kind {
            return
        }
        let shape = annotation.boundsWithPointer
        let painted = annotation.paintedBounds.insetBy(dx: -margin, dy: -margin)
        var minX = contentRect.minX, minY = contentRect.minY, maxX = contentRect.maxX, maxY = contentRect.maxY
        if shape.minX < minX { minX = painted.minX }
        if shape.minY < minY { minY = painted.minY }
        if shape.maxX > maxX { maxX = painted.maxX }
        if shape.maxY > maxY { maxY = painted.maxY }
        contentRect = CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY).integral
    }

    public mutating func shrinkPadding(margin: CGFloat) {
        let image = fullRect
        guard contentRect.minX < image.minX || contentRect.minY < image.minY || contentRect.maxX > image.maxX || contentRect.maxY > image.maxY else {
            return
        }
        let shapes = annotations.filter { annotation in
            if case .spotlight = annotation.kind { return false }
            return true
        }.map { (annotation: $0, bounds: $0.boundsWithPointer) }
        let capture = capturePaintedBounds
        func edge(_ current: CGFloat, image imageEdge: CGFloat, reaches: ((CGRect) -> Bool), painted paintedEdge: ((CGRect) -> CGFloat), outward: CGFloat) -> CGFloat {
            guard (current - imageEdge) * outward > 0 else {
                return current
            }
            let needed = shapes.filter { reaches($0.bounds) }
                .map { paintedEdge($0.annotation.paintedBounds.insetBy(dx: -margin, dy: -margin)) }
                .reduce(paintedEdge(capture)) { outward > 0 ? max($0, $1) : min($0, $1) }
            return outward > 0 ? min(current, needed) : max(current, needed)
        }
        let minX = edge(contentRect.minX, image: image.minX, reaches: { $0.minX < image.minX }, painted: { $0.minX }, outward: -1)
        let minY = edge(contentRect.minY, image: image.minY, reaches: { $0.minY < image.minY }, painted: { $0.minY }, outward: -1)
        let maxX = edge(contentRect.maxX, image: image.maxX, reaches: { $0.maxX > image.maxX }, painted: { $0.maxX }, outward: 1)
        let maxY = edge(contentRect.maxY, image: image.maxY, reaches: { $0.maxY > image.maxY }, painted: { $0.maxY }, outward: 1)
        contentRect = CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY).integral
        clampCrop()
    }

    public mutating func fitToContent(margin: CGFloat) {
        contentRect = annotations.reduce(capturePaintedBounds) { canvas, annotation in
            if case .spotlight = annotation.kind {
                return canvas
            }
            return canvas.union(annotation.paintedBounds.insetBy(dx: -margin, dy: -margin))
        }.integral
        clampCrop()
    }

    public var softSpotlights: [(rect: CGRect, style: SpotlightStyle, cornerRadius: CGFloat?)] {
        annotations.compactMap { annotation in
            guard case let .spotlight(rect, style) = annotation.kind, !rect.isEmpty, style.softEdge > 0 else {
                return nil
            }
            return (rect, style, annotation.cornerRadius)
        }
    }

    public var spotlightStyle: SpotlightStyle? { annotations.spotlightStyle }

    public mutating func setSpotlights(effect: SpotlightStyle.Effect, strength: Double) {
        for index in annotations.indices {
            annotations[index].setSpotlightLook(effect: effect, strength: strength)
        }
    }

    public mutating func trimToImage() {
        contentRect = capturePaintedBounds.integral
        frame = .none
        clampCrop()
    }

    public var canTrimToImage: Bool { !capturePaintedBounds.contains(contentRect) || !frame.isNone }

    public var snapshot: EditorSnapshot {
        EditorSnapshot(
            annotations: annotations, contentRect: contentRect, frameCrop: frameCrop, isFrameCropHidden: isFrameCropHidden,
            background: background, captureCornerRadius: captureCornerRadius, captureStyle: captureStyle,
            backgroundFill: backgroundFill, frame: frame.isNone ? nil : frame
        )
    }

    public mutating func restore(_ snapshot: EditorSnapshot) {
        annotations = snapshot.annotations
        contentRect = snapshot.contentRect
        frameCrop = snapshot.frameCrop
        isFrameCropHidden = snapshot.isFrameCropHidden
        background = snapshot.background
        captureCornerRadius = snapshot.captureCornerRadius
        captureStyle = snapshot.captureStyle
        backgroundFill = snapshot.backgroundFill
        frame = snapshot.frame ?? .none
    }
}

public struct EditorSnapshot: Equatable, Sendable, Codable {
    public var annotations: [Annotation]
    public var contentRect: CGRect
    public var frameCrop: CGRect?
    public var isFrameCropHidden: Bool
    public var background: RGBA?
    public var captureCornerRadius: CGFloat
    public var captureStyle: ObjectStyle
    public var backgroundFill: BackgroundFill?
    public var frame: CanvasFrame?

    public init(
        annotations: [Annotation], contentRect: CGRect, frameCrop: CGRect?, isFrameCropHidden: Bool, background: RGBA?,
        captureCornerRadius: CGFloat, captureStyle: ObjectStyle, backgroundFill: BackgroundFill? = nil, frame: CanvasFrame? = nil
    ) {
        self.annotations = annotations
        self.contentRect = contentRect
        self.frameCrop = frameCrop
        self.isFrameCropHidden = isFrameCropHidden
        self.background = background
        self.captureCornerRadius = captureCornerRadius
        self.captureStyle = captureStyle
        self.backgroundFill = backgroundFill
        self.frame = frame
    }
}

private let lastCapturePicture = Mutex<(base: CGImage, rect: CGRect, picture: CGImage)?>(nil)

private let lastCaptureTransparency = Mutex<(image: CGImage, transparent: Bool)?>(nil)

extension EditorDocument {
    public static func forgetCaptureTransparency() {
        lastCaptureTransparency.withLock { $0 = nil }
        lastCapturePicture.withLock { $0 = nil }
    }

    public var clampedCaptureCornerRadius: CGFloat {
        BoxShape.cornerRadius(drawnCaptureCornerRadius, in: captureRect)
    }

    public var capturePaintedBounds: CGRect {
        drawnCaptureStyle.paintedRect(around: fullRect)
    }

    public var capturePicture: CGImage {
        let shown = captureRect
        guard shown != fullRect, !shown.isEmpty else {
            return base
        }
        let base = base
        if let known = lastCapturePicture.withLock({ $0.flatMap { $0.base === base && $0.rect == shown ? $0.picture : nil } }) {
            return known
        }
        guard let picture = base.cropping(to: shown) else {
            return base
        }
        lastCapturePicture.withLock { $0 = (base, shown, picture) }
        return picture
    }

    public func styleKind(of target: StyleTarget) -> StyleKind? {
        switch target {
        case .capture: .capture
        case let .annotation(id): annotations.first { $0.id == id }?.styleKind
        }
    }

    public func hasTransparency(of target: StyleTarget) -> Bool {
        switch target {
        case .capture:
            let base = base
            if let known = lastCaptureTransparency.withLock({ $0.flatMap { $0.image === base ? $0.transparent : nil } }) {
                return known
            }
            let transparent = base.hasTransparentPixels
            lastCaptureTransparency.withLock { $0 = (base, transparent) }
            return transparent
        case let .annotation(id):
            return annotations.first { $0.id == id }?.hasTransparency ?? false
        }
    }

    public func style(of target: StyleTarget) -> ObjectStyle {
        switch target {
        case .capture: captureStyle
        case let .annotation(id): annotations.first { $0.id == id }?.style ?? ObjectStyle()
        }
    }

    public func cornerRadius(of target: StyleTarget) -> CGFloat {
        switch target {
        case .capture: captureCornerRadius
        case let .annotation(id): annotations.first { $0.id == id }?.cornerRadius ?? 0
        }
    }

    public mutating func setStyle(_ style: ObjectStyle, of target: StyleTarget, margin: CGFloat) {
        guard let kind = styleKind(of: target) else {
            return
        }
        let style = style.restricted(to: kind, transparent: style.border?.kind == .outline && hasTransparency(of: target))
        switch target {
        case .capture:
            captureStyle = usesWindowShadow ? ObjectStyle() : style
            growToFitCapture()
        case let .annotation(id):
            guard let index = annotations.firstIndex(where: { $0.id == id }), !annotations[index].isLocked else {
                return
            }
            annotations[index].style = style
            grow(toFit: annotations[index], margin: margin)
        }
        shrinkPadding(margin: margin)
    }

    public mutating func setCornerRadius(_ radius: CGFloat, of target: StyleTarget) {
        let radius = max(0, radius)
        switch target {
        case .capture:
            captureCornerRadius = usesWindowShadow ? 0 : radius
        case let .annotation(id):
            guard let index = annotations.firstIndex(where: { $0.id == id }), annotations[index].styleKind?.takesCorners == true, !annotations[index].isLocked else {
                return
            }
            annotations[index].cornerRadius = radius == 0 ? nil : radius
        }
    }

    public func copyStyle(of target: StyleTarget, scale: CGFloat) -> CopiedStyle? {
        guard let kind = styleKind(of: target) else {
            return nil
        }
        return CopiedStyle(style: style(of: target).scaled(by: 1 / scale), cornerRadius: cornerRadius(of: target) / scale, source: kind, fromShape: isShapeWithCorners(target))
    }

    public mutating func pasteStyle(_ copied: CopiedStyle, to targets: [StyleTarget], scale: CGFloat, margin: CGFloat) {
        for target in targets {
            guard let kind = styleKind(of: target) else {
                continue
            }
            let transparent = copied.style.border?.kind == .outline && hasTransparency(of: target)
            setStyle(copied.pasted(on: style(of: target), of: kind, transparent: transparent, scale: scale), of: target, margin: margin)
            if let radius = copied.pastedCornerRadius(on: kind, ontoShape: isShapeWithCorners(target), scale: scale) {
                if case let .annotation(id) = target, let index = annotations.firstIndex(where: { $0.id == id }), annotations[index].roundsShape, !annotations[index].isLocked {
                    annotations[index].cornerRadius = radius == 0 ? nil : radius
                } else {
                    setCornerRadius(radius, of: target)
                }
            }
        }
    }

    private func isShapeWithCorners(_ target: StyleTarget) -> Bool {
        if case let .annotation(id) = target { annotations.first { $0.id == id }?.roundsShape == true } else { false }
    }

    public var imageStyleTargets: [StyleTarget] {
        [.capture] + annotations.filter { $0.styleKind == .image }.map { .annotation($0.id) }
    }

    public mutating func growToFitCapture() {
        contentRect = contentRect.union(capturePaintedBounds).integral
    }
}

public extension EditorDocument {
    func captureHas(_ newCaptureStyle: CopiedStyle?, scale: CGFloat) -> Bool {
        guard let newCaptureStyle, let style = self.newCaptureStyle(scale: scale) else {
            return false
        }
        return style.isSameStyle(as: newCaptureStyle)
    }

    func newCaptureStyle(scale: CGFloat) -> CopiedStyle? {
        guard var style = copyStyle(of: .capture, scale: scale) else {
            return nil
        }
        if !frame.isNone || backgroundFill != nil {
            style.canvas = CanvasStyle(background: background, fill: backgroundFill, padding: frame.padding / scale, aspect: frame.aspect)
        }
        return style
    }

    mutating func applyCanvas(_ canvas: CanvasStyle, scale: CGFloat) {
        if canvas.background != nil || background == nil {
            background = canvas.background
        }
        backgroundFill = canvas.fill
        frame = CanvasFrame(padding: canvas.padding * scale, aspect: canvas.aspect)
    }
}

extension EditorDocument {
    public mutating func cropImage(_ id: UUID, to visible: CGRect, margin: CGFloat) {
        guard let index = annotations.firstIndex(where: { $0.id == id }), case let .image(image, _) = annotations[index].kind,
              let full = annotations[index].imageFullRect else {
            return
        }
        let kept = visible.intersection(full)
        guard !kept.isNull, kept.width >= 1, kept.height >= 1 else {
            return
        }
        annotations[index].kind = .image(image, rect: kept)
        annotations[index].imageCrop = ImageCrop(visible: kept, within: full)
        grow(toFit: annotations[index], margin: margin)
        shrinkPadding(margin: margin)
    }

    public mutating func resetImageCrop(_ id: UUID, margin: CGFloat) {
        guard let index = annotations.firstIndex(where: { $0.id == id }), case let .image(image, _) = annotations[index].kind,
              let full = annotations[index].imageFullRect, annotations[index].imageCrop != nil else {
            return
        }
        annotations[index].kind = .image(image, rect: full)
        annotations[index].imageCrop = nil
        grow(toFit: annotations[index], margin: margin)
        shrinkPadding(margin: margin)
    }
}

extension EditorDocument {
    @discardableResult
    public mutating func deleteLayers(_ ids: Set<UUID>, margin: CGFloat) -> Set<UUID> {
        let removable = Set(annotations.filter { ids.contains($0.id) && !$0.isLocked }.map(\.id))
        guard !removable.isEmpty else {
            return []
        }
        annotations.removeAll { removable.contains($0.id) }
        shrinkPadding(margin: margin)
        return removable
    }
}

extension EditorDocument {
    @discardableResult
    public mutating func paste(_ annotation: Annotation, step: CGFloat, margin: CGFloat) -> UUID {
        var copy = annotation.withNewID()
        copy.isHidden = false
        copy.isLocked = false
        if case let .counter(_, center) = copy.kind {
            copy.kind = .counter(annotations.nextCounterNumber, center: center)
        }
        let offset = CGVector(dx: step, dy: step)
        copy.offset(by: offset)
        let bounds = copy.bounds
        if !bounds.intersects(canvasRect) {
            copy.offset(by: CGVector(dx: canvasRect.midX - bounds.midX, dy: canvasRect.midY - bounds.midY))
        }
        if step > 0 {
            while annotations.contains(where: { $0.bounds == copy.bounds }) {
                copy.offset(by: offset)
            }
        }
        annotations.append(copy)
        grow(toFit: copy, margin: margin)
        return copy.id
    }

    public mutating func move(_ id: UUID, by delta: CGVector, margin: CGFloat) {
        guard let index = annotations.firstIndex(where: { $0.id == id }) else {
            return
        }
        annotations[index].offset(by: delta)
        grow(toFit: annotations[index], margin: margin)
        shrinkPadding(margin: margin)
    }

    public mutating func drag(_ id: UUID, by delta: CGVector, margin: CGFloat) {
        guard let index = annotations.firstIndex(where: { $0.id == id }) else {
            return
        }
        annotations[index].moveBubble(by: delta)
        grow(toFit: annotations[index], margin: margin)
        shrinkPadding(margin: margin)
    }
}

extension EditorDocument {
    public static func placementSize(of image: CGImage, scale: CGFloat, documentScale: CGFloat) -> CGSize {
        let factor = max(1, documentScale / max(scale, 1))
        return CGSize(width: CGFloat(image.width) * factor, height: CGFloat(image.height) * factor)
    }

    public func rectBesideCanvas(_ size: CGSize, gap: CGFloat) -> CGRect {
        let canvas = canvasRect
        let origin: CGPoint
        if visibleCrop == nil {
            origin = CGPoint(x: canvas.maxX + gap, y: canvas.minY)
        } else {
            origin = CGPoint(x: canvas.midX - size.width / 2, y: canvas.midY - size.height / 2)
        }
        return CGRect(origin: CGPoint(x: origin.x.rounded(), y: origin.y.rounded()), size: size)
    }

    @discardableResult
    public mutating func addImage(_ image: CGImage, scale: CGFloat, documentScale: CGFloat, centeredAt point: CGPoint?, margin: CGFloat) -> UUID {
        let size = Self.placementSize(of: image, scale: scale, documentScale: documentScale)
        let rect: CGRect
        if let point {
            rect = CGRect(origin: CGPoint(x: (point.x - size.width / 2).rounded(), y: (point.y - size.height / 2).rounded()), size: size)
        } else {
            rect = rectBesideCanvas(size, gap: margin)
        }
        let annotation = Annotation(kind: .image(AnnotationImage(image), rect: rect), color: RGBA(0, 0, 0), lineWidth: 0)
        annotations.append(annotation)
        grow(toFit: annotation, margin: margin)
        return annotation.id
    }

    @discardableResult
    public mutating func addSticker(_ sticker: Sticker, side: CGFloat, centeredAt point: CGPoint, scale: CGFloat = 1, margin: CGFloat = 0) -> UUID? {
        let side = max(side.rounded(), AnnotationImage.minSide)
        guard let fallback = StickerArt.image(of: sticker, side: Sticker.fallbackSide(forPlaced: side)) else {
            return nil
        }
        let rect = CGRect(x: (point.x - side / 2).rounded(), y: (point.y - side / 2).rounded(), width: side, height: side)
        var annotation = Annotation(kind: .image(AnnotationImage(fallback), rect: rect), color: RGBA(0, 0, 0), lineWidth: 0)
        annotation.sticker = sticker
        annotation.style = Sticker.edgeStyle(side: side, scale: scale)
        annotations.append(annotation)
        grow(toFit: annotation, margin: margin)
        return annotation.id
    }

    public mutating func setStickerTint(_ tint: RGBA?, of id: UUID) {
        guard let index = annotations.firstIndex(where: { $0.id == id }), var sticker = annotations[index].sticker, sticker.takesTint,
              sticker.tint != tint, !annotations[index].isLocked, case let .image(_, rect) = annotations[index].kind else {
            return
        }
        sticker.tint = tint
        guard let fallback = StickerArt.image(of: sticker, side: Sticker.fallbackSide(forPlaced: max(rect.width, rect.height))) else {
            return
        }
        annotations[index].kind = .image(AnnotationImage(fallback), rect: rect)
        annotations[index].sticker = sticker
    }
}
