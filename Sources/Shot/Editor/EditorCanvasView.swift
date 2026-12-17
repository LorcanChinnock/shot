import AppKit
import QuartzCore
import ShotCore

final class EditorCanvasView: NSView, NSTextFieldDelegate {
    private let model: EditorModel
    private var draft: Annotation?
    private var landing: (id: UUID, start: CFTimeInterval)?
    private var landingLink: CADisplayLink?
    private enum CropDrag {
        case handle(CropHandle, start: CGRect)
        case move(start: CGRect, from: CGPoint)
        case draw(start: CGRect)
    }
    private var cropDrag: CropDrag?
    private var dragStart: CGPoint?
    private var lastPoint: CGPoint?
    private var movedSinceMouseDown = false
    private var movingSelection = false
    private var pressedText: Annotation?
    private var pressedTextWasSelected = false
    private var textField: RunsTextField?
    private var stickerTextField: StickerTextField?
    private var relabellingID: UUID?
    private var editingText: Annotation? {
        get { model.editingText }
        set { model.editingText = newValue }
    }
    private var resizeHandle: AnnotationHandle?
    private var resizeStart: Annotation?
    private var spaceMove: (origin: CGPoint, shape: Annotation)?
    private var zoomedViewport: Viewport?
    private var spaceHeld = false
    private var panPoint: CGPoint?
    var onImageRectChange: ((CGRect) -> Void)?
    private var hoveredImageID: UUID? {
        didSet {
            if hoveredImageID != oldValue {
                needsDisplay = true
                window?.invalidateCursorRects(for: self)
            }
        }
    }
    private var hoverArea: NSTrackingArea?
    private var hoverPoint: CGPoint? {
        didSet {
            if selectionShowsHandles(hoveredAt: hoverPoint) != selectionShowsHandles(hoveredAt: oldValue) {
                needsDisplay = true
                window?.invalidateCursorRects(for: self)
            }
        }
    }

    init(model: EditorModel) {
        self.model = model
        super.init(frame: .zero)
        registerForDraggedTypes([NSPasteboard.PasteboardType.fileURL, .shotSticker] + NSImage.imageTypes.map { NSPasteboard.PasteboardType($0) })
        model.commitPendingText = { [weak self] in self?.commitText() }
        model.visibleImageRect = { [weak self] in self?.visibleImageRect }
        model.showCharacterPalette = { [weak self] in
            guard let self else {
                return
            }
            window?.makeFirstResponder(self)
            NSApp.orderFrontCharacterPalette(self)
        }
        observe()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override var isFlipped: Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override var acceptsFirstResponder: Bool { textField == nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private func observe() {
        withObservationTracking {
            _ = model.document.annotations
            _ = model.document.canvasRect
            _ = model.document.background
            _ = model.cropDraft
            _ = model.cropBarClearance
            _ = model.styleBarClearance
            _ = model.stylePreview
            _ = model.selectedIDs
            _ = model.revealedID
            _ = model.tool
            _ = model.editingText
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.viewportDidChange()
                if let self {
                    self.window?.invalidateCursorRects(for: self)
                }
                self?.observe()
            }
        }
    }

    override func layout() {
        super.layout()
        viewportDidChange()
    }

    private var canvasRect: CGRect { displayDocument.canvasRect }

    private var displayDocument: EditorDocument {
        var doc = model.previewDocument
        if let relabellingID, let index = doc.annotations.firstIndex(where: { $0.id == relabellingID }) {
            doc.annotations[index] = doc.annotations[index].withoutStickerLabel
        }
        for pending in [draft, editingPaper].compactMap({ $0 }) {
            doc.grow(toFit: pending, margin: model.canvasMargin)
        }
        if model.tool == .crop {
            doc.isFrameCropHidden = true
            if let id = model.cropImageID, let index = doc.annotations.firstIndex(where: { $0.id == id }),
               case let .image(image, _) = doc.annotations[index].kind, let full = doc.annotations[index].imageFullRect {
                doc.annotations[index].kind = .image(image, rect: full)
                doc.annotations[index].imageCrop = nil
                doc.grow(toFit: doc.annotations[index], margin: model.canvasMargin)
            }
        }
        return doc
    }

    private var fitViewport: Viewport {
        .fit(canvasRect, in: viewportSize, maxScale: Viewport.scale(forZoom: 1, pixelsPerPoint: model.scale), top: styleBarTop)
    }

    private var viewport: Viewport {
        zoomedViewport.map(clamped) ?? fitViewport
    }

    private func clamped(_ viewport: Viewport) -> Viewport {
        viewport.clamped(to: canvasRect, in: viewportSize, bottom: model.tool == .crop ? 0 : model.canvasFootHeight, top: styleBarTop)
    }

    private var styleBarTop: CGFloat {
        model.tool == .crop ? 0 : model.styleBarClearance
    }

    private var viewportSize: CGSize {
        CGSize(width: bounds.width, height: max(1, bounds.height - (model.tool == .crop ? model.cropBarClearance : 0)))
    }

    private var viewScale: CGFloat { viewport.scale }

    private var handleTolerance: CGFloat { 6 / viewScale }
    private static let dragThreshold: CGFloat = 4

    private func selectionShowsHandles(hoveredAt hover: CGPoint?) -> Bool {
        model.selection.map { model.tool.showsHandles(of: $0, hoveredAt: hover, tolerance: handleTolerance, revealed: isRevealed($0)) } ?? false
    }

    private func isRevealed(_ selection: Annotation) -> Bool {
        selection.id == model.revealedID
    }

    private func textOrNote(at point: CGPoint) -> Annotation? {
        guard let index = model.document.annotations.topmostIndex(at: point, tolerance: handleTolerance) else {
            return nil
        }
        let hit = model.document.annotations[index]
        switch hit.kind {
        case .text, .note: return hit
        default: return nil
        }
    }

    private var imageRect: CGRect { viewport.viewRect(canvasRect) }

    private func imagePoint(_ event: NSEvent) -> CGPoint {
        viewport.imagePoint(convert(event.locationInWindow, from: nil))
    }

    private func viewRect(_ imageRect: CGRect) -> CGRect {
        viewport.viewRect(imageRect)
    }

    private func land(_ id: UUID) {
        guard !Motion.reduced else {
            return
        }
        landing = (id, CACurrentMediaTime())
        if landingLink == nil {
            let link = displayLink(target: self, selector: #selector(landingFrame))
            link.add(to: .main, forMode: .common)
            landingLink = link
        }
    }

    @objc private func landingFrame(_ link: CADisplayLink) {
        needsDisplay = true
        guard let landing, CACurrentMediaTime() - landing.start < Moment.markLand.duration else {
            landing = nil
            landingLink?.invalidate()
            landingLink = nil
            return
        }
    }

    private static let checkerboard = NSColor(patternImage: NSImage(size: NSSize(width: 16, height: 16), flipped: false) { rect in
        NSColor.white.setFill()
        rect.fill()
        NSColor(white: 0.85, alpha: 1).setFill()
        NSRect(x: 0, y: 0, width: 8, height: 8).fill()
        NSRect(x: 8, y: 8, width: 8, height: 8).fill()
        return true
    })

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else {
            return
        }
        var doc = displayDocument
        if let landing, let index = doc.annotations.firstIndex(where: { $0.id == landing.id }) {
            let progress = (CACurrentMediaTime() - landing.start) / Moment.markLand.duration
            doc.annotations[index] = doc.annotations[index].scaled(by: Moment.popScale(progress))
        }
        if let editingText {
            doc.annotations.removeAll { $0.id == editingText.id }
        }
        if let draft, case .spotlight = draft.kind {
            doc.annotations.append(draft)
        }
        let rect = imageRect
        let cornerRadius = doc.clampedCaptureCornerRadius
        if doc.background == nil, doc.hasPadding || cornerRadius > 0 {
            ctx.saveGState()
            ctx.clip(to: rect)
            let transparent = NSBezierPath(rect: rect)
            if !doc.captureRect.isEmpty {
                let radius = cornerRadius * viewScale
                transparent.append(NSBezierPath(roundedRect: viewRect(doc.captureRect), xRadius: radius, yRadius: radius))
            }
            transparent.windingRule = .evenOdd
            Self.checkerboard.setFill()
            transparent.fill()
            ctx.restoreGState()
        }
        ctx.saveGState()
        ctx.translateBy(x: rect.minX, y: rect.maxY)
        ctx.scaleBy(x: viewScale, y: -viewScale)
        ctx.interpolationQuality = viewScale * (window?.backingScaleFactor ?? 2) >= 2 ? .none : .high
        AnnotationRenderer.render(doc, into: ctx)
        ctx.restoreGState()
        for unclipped in [draft, editingPaper].compactMap({ $0 }) {
            ctx.saveGState()
            ctx.translateBy(x: rect.minX, y: rect.minY)
            ctx.scaleBy(x: viewScale, y: viewScale)
            ctx.translateBy(x: -doc.canvasRect.minX, y: -doc.canvasRect.minY)
            AnnotationRenderer.draw(unclipped, base: doc.base, over: doc.annotations[...], in: ctx)
            ctx.restoreGState()
        }
        drawImageEdge(around: rect)
        if let textBoxDraft {
            SelectionStyle.outline(viewRect(textBoxDraft))
        }
        if let textField, case .text = editingText?.kind, editingText?.textWidth != nil {
            SelectionStyle.outline(textField.frame)
        }

        for other in model.document.annotations where model.selectedIDs.count > 1 && model.selectedIDs.contains(other.id) {
            outlineSelection(of: other)
        }
        if selectionShowsHandles(hoveredAt: hoverPoint), let selected = model.selection, selected.id != editingText?.id {
            outlineSelection(of: selected)
            if editingText == nil, !selected.isLocked {
                if let stem = selected.turnStem(tolerance: handleTolerance) {
                    SelectionStyle.stem(
                        from: viewRect(CGRect(origin: stem.from, size: .zero)).origin, to: viewRect(CGRect(origin: stem.to, size: .zero)).origin
                    )
                }
                for handle in selected.handles {
                    SelectionStyle.handle(at: viewRect(CGRect(origin: handle.point, size: .zero)).origin, round: handle.handle == .tip)
                }
                let radiusHandles = selected.radiusHandles(tolerance: handleTolerance)
                for handle in radiusHandles {
                    SelectionStyle.handle(at: viewRect(CGRect(origin: handle.point, size: .zero)).origin, round: true)
                }
                if movedSinceMouseDown, let dragged = radiusHandles.first(where: { $0.handle == resizeHandle }), let radius = selected.cornerBox?.radius {
                    drawRadiusLabel(radius / model.scale, near: viewRect(CGRect(origin: dragged.point, size: .zero)).origin)
                }
            }
        }
        for badge in cropBadges {
            drawCropBadge(at: badge.center)
        }
        if model.tool == .crop, let cropDraft = model.cropDraft {
            drawCrop(viewRect(cropDraft), over: viewRect(cropBounds), in: ctx)
        }
    }

    private func outlineSelection(of annotation: Annotation) {
        if annotation.isTurned {
            SelectionStyle.outline(through: annotation.turnedCorners.map { viewRect(CGRect(origin: $0, size: .zero)).origin })
        } else {
            SelectionStyle.outline(viewRect(annotation.selectionBounds))
        }
    }

    private var cropBadges: [(id: UUID, center: CGPoint)] {
        guard model.tool != .crop, editingText == nil, !(dragStart != nil && movedSinceMouseDown) else {
            return []
        }
        let withHandles = selectionShowsHandles(hoveredAt: hoverPoint) ? model.selection.flatMap { $0.isLocked ? nil : $0.id } : nil
        return model.document.annotations.compactMap { annotation in
            let selected = model.selectedIDs.contains(annotation.id)
            guard CanvasCropBadge.shows(on: annotation, selected: selected, hovered: annotation.id == hoveredImageID) else {
                return nil
            }
            let rect = viewRect(annotation.bounds)
            guard rect.intersects(bounds) else {
                return nil
            }
            return (annotation.id, CanvasCropBadge.center(of: rect, clearOfHandle: annotation.id == withHandles, in: bounds))
        }
    }

    private func cropBadge(at viewPoint: CGPoint) -> UUID? {
        cropBadges.last { CanvasCropBadge.contains(viewPoint, center: $0.center) }?.id
    }

    private func drawCropBadge(at center: CGPoint) {
        let dark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let increased = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        let size = CanvasCropBadge.diameter
        let box = CGRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size)
        let circle = NSBezierPath(ovalIn: box)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(dark ? 0.4 : 0.2)
        shadow.shadowBlurRadius = 3
        shadow.shadowOffset = NSSize(width: 0, height: -1)
        shadow.set()
        (dark ? Self.badgeDarkFill : NSColor.white).setFill()
        circle.fill()
        NSGraphicsContext.restoreGraphicsState()
        let ink = dark ? Self.lightInk : Theme.inkNS
        let edge = increased ? ink.withAlphaComponent(0.6) : (dark ? NSColor.white.withAlphaComponent(0.18) : ink.withAlphaComponent(0.2))
        edge.setStroke()
        let rim = NSBezierPath(ovalIn: box.insetBy(dx: 0.5, dy: 0.5))
        rim.lineWidth = 1
        rim.stroke()
        let symbolColor = increased || dark ? ink : NSColor(srgbRed: 0x3A / 255, green: 0x39 / 255, blue: 0x3F / 255, alpha: 1)
        let config = NSImage.SymbolConfiguration(pointSize: 9, weight: .bold).applying(.init(paletteColors: [symbolColor]))
        guard let symbol = NSImage(systemSymbolName: "crop", accessibilityDescription: nil)?.withSymbolConfiguration(config) else {
            return
        }
        let symbolSize = symbol.size
        symbol.draw(
            in: CGRect(x: center.x - symbolSize.width / 2, y: center.y - symbolSize.height / 2, width: symbolSize.width, height: symbolSize.height),
            from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil
        )
    }

    private static let badgeDarkFill = NSColor(srgbRed: 0x2C / 255, green: 0x2C / 255, blue: 0x30 / 255, alpha: 1)
    private static let lightInk = NSColor(srgbRed: 0xED / 255, green: 0xEB / 255, blue: 0xE6 / 255, alpha: 1)

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if hoverArea == nil {
            let area = NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self)
            addTrackingArea(area)
            hoverArea = area
        }
    }

    override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        let viewPoint = convert(event.locationInWindow, from: nil)
        hoverPoint = viewport.imagePoint(viewPoint)
        if let badge = cropBadge(at: viewPoint) {
            hoveredImageID = badge
            setToolTip(String(localized: "Crop Image"))
            return
        }
        setToolTip(nil)
        let point = viewport.imagePoint(viewPoint)
        let hit = model.document.annotations.topmostIndex(at: point, tolerance: handleTolerance).map { model.document.annotations[$0] }
        hoveredImageID = hit?.imageFullRect != nil ? hit?.id : nil
        if model.tool.placesNotes, textField == nil, !spaceHeld {
            (hit?.clickEditsText(at: point) == true ? NSCursor.iBeam : restingCursor).set()
        }
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        hoveredImageID = nil
        hoverPoint = nil
        setToolTip(nil)
    }

    private func setToolTip(_ tip: String?) {
        if toolTip != tip {
            toolTip = tip
        }
    }

    private func drawImageEdge(around rect: CGRect) {
        let dark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let width: CGFloat = dark ? 0.5 : 1
        let color: NSColor = if NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast {
            (dark ? NSColor.white : Theme.inkNS).withAlphaComponent(0.5)
        } else {
            dark ? NSColor.white.withAlphaComponent(0.1) : Theme.inkNS.withAlphaComponent(0.08)
        }
        color.setStroke()
        let edge = NSBezierPath(rect: rect.insetBy(dx: -width / 2, dy: -width / 2))
        edge.lineWidth = width
        edge.stroke()
    }

    private func drawCrop(_ crop: CGRect, over canvas: CGRect, in ctx: CGContext) {
        let dark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let increased = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        let outside = NSBezierPath(rect: canvas)
        outside.append(NSBezierPath(rect: crop))
        outside.windingRule = .evenOdd
        ctx.saveGState()
        outside.addClip()
        let wash = dark ? NSColor(srgbRed: 0x15 / 255, green: 0x15 / 255, blue: 0x17 / 255, alpha: 1) : NSColor(srgbRed: 0xEC / 255, green: 0xEA / 255, blue: 0xE5 / 255, alpha: 1)
        wash.withAlphaComponent(increased ? 0.85 : 0.72).setFill()
        canvas.fill()
        ctx.restoreGState()

        NSColor.white.withAlphaComponent(increased ? 1 : 0.8).setFill()
        for third in [1.0 / 3, 2.0 / 3] {
            NSRect(x: (crop.minX + crop.width * third).rounded() - 0.5, y: crop.minY, width: 1, height: crop.height).fill()
            NSRect(x: crop.minX, y: (crop.minY + crop.height * third).rounded() - 0.5, width: crop.width, height: 1).fill()
        }

        let ink = dark ? NSColor(srgbRed: 0xED / 255, green: 0xEB / 255, blue: 0xE6 / 255, alpha: 1) : Theme.inkNS
        let edge: NSColor = dark ? .black : .white
        edge.setStroke()
        let halo = NSBezierPath(rect: crop.insetBy(dx: -0.5, dy: -0.5))
        halo.lineWidth = 1
        halo.stroke()
        ink.setStroke()
        let outline = NSBezierPath(rect: crop.insetBy(dx: 0.75, dy: 0.75))
        outline.lineWidth = 1.5
        outline.stroke()

        ink.setFill()
        for path in Self.cropMarks(crop) {
            edge.setStroke()
            path.lineWidth = 2
            path.stroke()
            path.fill()
        }
    }

    private static func cropMarks(_ crop: CGRect) -> [NSBezierPath] {
        let corners = CropMarks.corners(of: crop).map { points in
            let path = NSBezierPath()
            path.move(to: points[0])
            points.dropFirst().forEach { path.line(to: $0) }
            path.close()
            return path
        }
        let bars = CropMarks.bars(of: crop).map { NSBezierPath(roundedRect: $0, xRadius: CropMarks.barRadius, yRadius: CropMarks.barRadius) }
        return corners + bars
    }

    private func beginCropDrag(at point: CGPoint) {
        guard let crop = model.cropDraft else {
            return
        }
        if let handle = CropGeometry.handle(at: point, in: crop, tolerance: handleTolerance) {
            cropDrag = .handle(handle, start: crop)
        } else if crop.contains(point), crop != cropBounds {
            cropDrag = .move(start: crop, from: point)
        } else {
            cropDrag = .draw(start: crop)
        }
    }

    private var cropBounds: CGRect { model.cropImageFullRect ?? canvasRect }

    @discardableResult
    private func stepCrop(right: CGFloat, up: CGFloat, resizing: Bool, announcing: Bool = true) -> Bool {
        guard let draft = model.cropDraft else {
            return false
        }
        let scale = max(viewScale, .leastNonzeroMagnitude)
        model.cropDraft = KeyboardArea.stepped(draft, right: right / scale, up: up / scale, resizing: resizing,
                                               ratio: model.cropAspect.ratio(for: draft.size), in: cropBounds)
        needsDisplay = true
        if announcing {
            NSAccessibility.post(element: self, notification: .announcementRequested, userInfo: [.announcement: cropSizeText, .priority: NSAccessibilityPriorityLevel.medium.rawValue])
        }
        return true
    }

    private var cropSizeText: String {
        let size = model.cropKeptSize
        return String(localized: "\(Int(size.width.rounded())) by \(Int(size.height.rounded())) pixels")
    }

    private lazy var cropElement: NSAccessibilityElement = {
        let element = NSAccessibilityElement()
        element.setAccessibilityRole(.group)
        element.setAccessibilityLabel(String(localized: "Crop"))
        element.setAccessibilityHelp(String(localized: "Arrow keys move the crop and Option-arrow keys resize it. Return applies it."))
        let step = KeyboardArea.step
        let steps: [(String, CGFloat, CGFloat, Bool)] = [
            (String(localized: "Move Left"), -step, 0, false), (String(localized: "Move Right"), step, 0, false),
            (String(localized: "Move Up"), 0, step, false), (String(localized: "Move Down"), 0, -step, false),
            (String(localized: "Make Wider"), step, 0, true), (String(localized: "Make Narrower"), -step, 0, true),
            (String(localized: "Make Taller"), 0, step, true), (String(localized: "Make Shorter"), 0, -step, true),
        ]
        element.setAccessibilityCustomActions(steps.map { name, right, up, resizing in
            NSAccessibilityCustomAction(name: name) { [weak self] in
                self?.stepCrop(right: right, up: up, resizing: resizing) ?? false
            }
        })
        return element
    }()

    private var cropSnap: CropSnap {
        let image = model.cropImageFullRect ?? model.document.fullRect
        return CropSnap(xs: [image.minX, image.maxX], ys: [image.minY, image.maxY], tolerance: 6 / viewScale)
    }

    private func dragCrop(to point: CGPoint, from start: CGPoint, shift: Bool) {
        guard let cropDrag else {
            return
        }
        let bounds = cropBounds
        func ratio(_ size: CGSize) -> CGFloat? {
            model.cropAspect.ratio(for: size) ?? (shift ? size.width / max(size.height, 1) : nil)
        }
        switch cropDrag {
        case let .handle(handle, startCrop):
            model.cropDraft = CropGeometry.resize(startCrop, handle: handle, to: point, within: bounds, ratio: ratio(startCrop.size), snap: cropSnap)
        case let .move(startCrop, from):
            model.cropDraft = CropGeometry.move(startCrop, dx: point.x - from.x, dy: point.y - from.y, within: bounds, snap: cropSnap)
        case .draw:
            let dragged = CGSize(width: abs(point.x - start.x), height: abs(point.y - start.y))
            let shape: CGFloat? = model.cropAspect.ratio(for: dragged) ?? (shift ? 1 : nil)
            if let drawn = CropGeometry.draw(from: start, to: point, within: bounds, ratio: shape, snap: cropSnap),
               drawn.width >= CropGeometry.minimumSize, drawn.height >= CropGeometry.minimumSize {
                model.cropDraft = drawn
            }
        }
    }

    private var restingCursor: NSCursor { spaceHeld || model.tool == .hand ? .openHand : .arrow }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: restingCursor)
        guard !spaceHeld, model.tool != .hand else {
            return
        }
        let size = CanvasCropBadge.diameter
        for badge in cropBadges {
            addCursorRect(CGRect(x: badge.center.x - size / 2, y: badge.center.y - size / 2, width: size, height: size), cursor: .pointingHand)
        }
    }

    private func beginPan(_ event: NSEvent) {
        panPoint = convert(event.locationInWindow, from: nil)
        NSCursor.closedHand.set()
    }

    private func continuePan(_ event: NSEvent) {
        guard let panPoint else {
            return
        }
        let point = convert(event.locationInWindow, from: nil)
        pan(by: CGVector(dx: point.x - panPoint.x, dy: point.y - panPoint.y))
        self.panPoint = point
    }

    private func endPan() {
        panPoint = nil
        restingCursor.set()
    }

    override func mouseDown(with event: NSEvent) {
        guard panPoint == nil else {
            return
        }
        let finishedTyping = textField != nil
        if finishedTyping {
            commitText()
            guard model.tool == .text || model.tool.placesNotes else {
                return
            }
        }
        window?.makeFirstResponder(self)
        if spaceHeld || model.tool == .hand {
            beginPan(event)
            return
        }
        if let badge = cropBadge(at: convert(event.locationInWindow, from: nil)) {
            movedSinceMouseDown = false
            model.cropImage(badge)
            return
        }
        let point = imagePoint(event)
        dragStart = point
        lastPoint = point
        movedSinceMouseDown = false
        let selectedBeforePress = model.selectedID
        if model.tool != .select, let selected = model.selection {
            if let handle = model.tool.pressedHandle(
                of: selected, at: point, hoveredAt: hoverPoint, tolerance: handleTolerance, revealed: isRevealed(selected)
            ) {
                resizeHandle = handle
                resizeStart = selected
                return
            }
            if model.tool.pressMoves(selected, at: point, hoveredAt: hoverPoint, tolerance: handleTolerance, revealed: isRevealed(selected)) {
                movingSelection = true
                return
            }
            model.selectedID = nil
        }
        hoverPoint = nil
        switch model.tool {
        case .select:
            let tolerance = 6 / viewScale
            let hit = model.document.annotations.topmostIndex(at: point, tolerance: tolerance).map { model.document.annotations[$0] }
            if event.clickCount == 2, let hit, case .note = hit.kind {
                model.selectedID = nil
                beginNote(hit)
            } else if event.clickCount == 2, let hit, case let .text(_, origin, _) = hit.kind {
                model.selectedID = nil
                beginText(at: origin, editing: hit)
            } else if event.clickCount == 2, let hit, hit.takesStickerText {
                beginStickerText(hit)
            } else if event.clickCount == 2, let hit, hit.isCroppableImage, !hit.isLocked {
                dragStart = nil
                model.cropImage(hit.id)
            } else if let selected = model.selection, !selected.isLocked, let handle = selected.handle(at: point, tolerance: handleTolerance) {
                resizeHandle = handle
                resizeStart = selected
            } else if let hit {
                model.selectedID = hit.id
            } else {
                model.selectedID = nil
            }
        case .crop:
            guard !CropGeometry.pressApplies(at: point, canvas: canvasRect, crop: model.cropDraft, tolerance: handleTolerance) else {
                dragStart = nil
                model.applyCrop()
                return
            }
            beginCropDrag(at: point)
        case .note, .callout:
            pressedText = textOrNote(at: point)
            if let pressedText, case .note = pressedText.kind {
                pressedTextWasSelected = pressedText.clickEditsText(at: point)
                if !pressedTextWasSelected {
                    model.selectedID = pressedText.id
                }
            } else {
                pressedTextWasSelected = finishedTyping || pressedText?.id == selectedBeforePress
                if let pressedText, !finishedTyping {
                    model.selectedID = pressedText.id
                }
            }
        case .counter:
            let counter = Annotation(kind: .counter(model.document.annotations.nextCounterNumber, center: point), color: model.nextColor, lineWidth: model.lineWidth)
            model.add(counter)
            land(counter.id)
        case .text:
            pressedText = textOrNote(at: point)
            pressedTextWasSelected = finishedTyping || pressedText?.id == selectedBeforePress
            if let pressedText, !finishedTyping {
                model.selectedID = pressedText.id
            }
        default:
            break
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard panPoint == nil else {
            continuePan(event)
            return
        }
        guard let start = dragStart, let last = lastPoint else {
            return
        }
        let point = imagePoint(event)
        if pressedText != nil {
            guard movedSinceMouseDown || hypot(point.x - start.x, point.y - start.y) >= Self.dragThreshold / viewScale else {
                return
            }
            if let pressedText, model.selectedID != pressedText.id {
                model.selectedID = pressedText.id
            }
            dragSelection(to: point, from: last, modifiers: event.modifierFlags)
            lastPoint = point
            return
        }
        if model.tool == .callout, draft == nil, resizeHandle == nil, !movingSelection,
           hypot(point.x - start.x, point.y - start.y) < Self.dragThreshold / viewScale {
            return
        }
        defer { lastPoint = point }
        if resizeHandle != nil || movingSelection {
            dragSelection(to: point, from: last, modifiers: event.modifierFlags)
            return
        }
        switch model.tool {
        case .select:
            dragSelection(to: point, from: last, modifiers: event.modifierFlags)
        case .crop:
            dragCrop(to: point, from: start, shift: event.modifierFlags.contains(.shift))
        case .text:
            needsDisplay = true
        case .arrow, .line, .shape, .pen, .note, .callout, .highlight, .spotlight, .redact, .counter, .hand:
            guard let drawn = AnnotationDraft.annotation(
                tool: model.tool, from: start, to: point, previous: draft,
                constrain: event.modifierFlags.contains(.shift), fromCenter: event.modifierFlags.contains(.option),
                minDistance: 1 / viewScale, style: model.draftStyle
            ) else {
                return
            }
            draft = drawn
            viewportDidChange()
        }
    }

    private func dragSelection(to point: CGPoint, from last: CGPoint, modifiers: NSEvent.ModifierFlags) {
        guard let id = model.selectedID, let index = model.document.annotations.firstIndex(where: { $0.id == id }), !model.document.annotations[index].isLocked else {
            return
        }
        if !movedSinceMouseDown {
            model.beginGesture()
            movedSinceMouseDown = true
        }
        let margin = model.canvasMargin
        if let resizeHandle, var resized = resizeStart {
            if let spaceMove {
                resized = spaceMove.shape
                resized.offset(by: CGVector(dx: point.x - spaceMove.origin.x, dy: point.y - spaceMove.origin.y))
            } else {
                resized.resize(resizeHandle, to: point, tolerance: handleTolerance, constrain: modifiers.contains(.shift), fromCenter: modifiers.contains(.option))
            }
            model.apply { doc in
                doc.annotations[index] = resized
                doc.grow(toFit: resized, margin: margin)
                doc.shrinkPadding(margin: margin)
            }
        } else {
            model.apply { $0.drag(id, by: CGVector(dx: point.x - last.x, dy: point.y - last.y), margin: margin) }
        }
    }

    override func mouseUp(with event: NSEvent) {
        if panPoint != nil {
            endPan()
            return
        }
        defer {
            draft = nil
            cropDrag = nil
            dragStart = nil
            resizeHandle = nil
            resizeStart = nil
            spaceMove = nil
            pressedText = nil
            movingSelection = false
            viewportDidChange()
        }
        if resizeHandle != nil || movingSelection, !model.tool.editsSelection {
            hoverPoint = imagePoint(event)
        }
        if let pressedText, resizeHandle == nil {
            if movedSinceMouseDown {
                model.endGesture()
            } else if pressedTextWasSelected {
                model.selectedID = nil
                if case .note = pressedText.kind {
                    beginNote(pressedText, caretAt: event.locationInWindow)
                } else if case let .text(_, origin, _) = pressedText.kind {
                    beginText(at: origin, editing: pressedText, caretAt: event.locationInWindow)
                }
            }
            return
        }
        if model.tool == .text, resizeHandle == nil, let start = dragStart {
            let box = textBox(from: start, to: imagePoint(event))
            beginText(at: box?.origin ?? start, box: box?.size)
            return
        }
        if model.tool == .note, resizeHandle == nil, let start = dragStart {
            beginNote(newNote(id: draft?.id ?? UUID(), from: start, to: imagePoint(event)))
            return
        }
        if model.tool == .callout, resizeHandle == nil, let start = dragStart {
            beginNote(AnnotationDraft.callout(
                id: draft?.id ?? UUID(), pointingAt: start, bubbleAt: draft == nil ? start : imagePoint(event), clickPlacesIn: canvasRect, style: model.draftStyle
            ))
            return
        }
        if let draft, case .spotlight = draft.kind, draft.bounds.isEmpty {
            return
        }
        if let draft, draft.bounds.width + draft.bounds.height >= 4 {
            model.add(AnnotationDraft.finished(draft, style: model.draftStyle, tolerance: AnnotationDraft.steadyTolerance / viewScale))
        }
        if movedSinceMouseDown {
            model.endGesture()
        }
    }

    override func otherMouseDown(with event: NSEvent) {
        guard event.buttonNumber == 2, dragStart == nil, panPoint == nil else {
            super.otherMouseDown(with: event)
            return
        }
        beginPan(event)
    }

    override func otherMouseDragged(with event: NSEvent) {
        guard event.buttonNumber == 2, panPoint != nil else {
            super.otherMouseDragged(with: event)
            return
        }
        continuePan(event)
    }

    override func otherMouseUp(with event: NSEvent) {
        guard event.buttonNumber == 2, panPoint != nil else {
            super.otherMouseUp(with: event)
            return
        }
        endPan()
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard model.tool != .crop, textField == nil else {
            return nil
        }
        let point = imagePoint(event)
        guard let index = model.document.annotations.topmostIndex(at: point, tolerance: 6 / viewScale) else {
            return nil
        }
        let hit = model.document.annotations[index]
        guard hit.isCroppableImage, !hit.isLocked else {
            return nil
        }
        model.selectedIDs = [hit.id]
        let menu = NSMenu()
        let crop = NSMenuItem(title: String(localized: "Crop Image"), action: #selector(cropImageFromMenu(_:)), keyEquivalent: "")
        crop.target = self
        crop.representedObject = hit.id
        menu.addItem(crop)
        if hit.imageCrop != nil {
            let reset = NSMenuItem(title: String(localized: "Reset Crop"), action: #selector(resetImageCropFromMenu(_:)), keyEquivalent: "")
            reset.target = self
            reset.representedObject = hit.id
            menu.addItem(reset)
        }
        menu.addItem(.separator())
        let save = NSMenuItem(title: String(localized: "Save as Sticker"), action: #selector(saveAsStickerFromMenu(_:)), keyEquivalent: "")
        save.target = self
        save.representedObject = hit.id
        menu.addItem(save)
        let lift = NSMenuItem(title: String(localized: "Lift Subject"), action: #selector(liftSubjectFromMenu(_:)), keyEquivalent: "")
        lift.target = self
        lift.representedObject = hit.id
        menu.addItem(lift)
        return menu
    }

    @objc private func liftSubjectFromMenu(_ item: NSMenuItem) {
        if let id = item.representedObject as? UUID {
            model.liftSubject(id)
        }
    }

    @objc private func saveAsStickerFromMenu(_ item: NSMenuItem) {
        if let id = item.representedObject as? UUID {
            model.saveAsSticker(id)
        }
    }

    @objc private func cropImageFromMenu(_ item: NSMenuItem) {
        guard let id = item.representedObject as? UUID else {
            return
        }
        model.cropImage(id)
        window?.makeFirstResponder(self)
    }

    @objc private func resetImageCropFromMenu(_ item: NSMenuItem) {
        if let id = item.representedObject as? UUID {
            model.resetImageCrop(id)
        }
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        draggedSticker(sender) != nil || Clipboard.hasImages(on: sender.draggingPasteboard) ? .copy : []
    }

    private func draggedSticker(_ sender: NSDraggingInfo) -> Sticker.Source? {
        let pasteboard = sender.draggingPasteboard
        let token = pasteboard.string(forType: .shotSticker) ?? pasteboard.data(forType: .shotSticker).flatMap { String(data: $0, encoding: .utf8) }
        return token.flatMap(Sticker.Source.init(token:))
    }

    private var visibleImageRect: CGRect? {
        let top = styleBarTop, foot = model.tool == .crop ? 0 : model.canvasFootHeight
        let shown = CGRect(x: 0, y: top, width: bounds.width, height: max(1, bounds.height - top - foot))
        let viewport = viewport
        let corner = viewport.imagePoint(shown.origin), far = viewport.imagePoint(CGPoint(x: shown.maxX, y: shown.maxY))
        let visible = Geometry.normalized(from: corner, to: far).intersection(canvasRect)
        return visible.isNull || visible.isEmpty ? nil : visible
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        if let sticker = draggedSticker(sender) {
            if textField != nil {
                commitText()
            }
            model.placeSticker(sticker, at: viewport.imagePoint(convert(sender.draggingLocation, from: nil)))
            window?.makeFirstResponder(self)
            return true
        }
        let images = Clipboard.images(on: sender.draggingPasteboard)
        guard !images.isEmpty else {
            return false
        }
        if textField != nil {
            commitText()
        }
        model.addImages(images, at: viewport.imagePoint(convert(sender.draggingLocation, from: nil)))
        window?.makeFirstResponder(self)
        return true
    }

    private static let nudgeDirections: [KeyCode: NudgeDirection] = [.leftArrow: .left, .rightArrow: .right, .downArrow: .down, .upArrow: .up]

    override func keyDown(with event: NSEvent) {
        if event.key == .space {
            if !spaceHeld, dragStart == nil {
                spaceHeld = true
                NSCursor.openHand.set()
            } else if resizeHandle != nil, spaceMove == nil, !event.isARepeat, let last = lastPoint,
                      let id = model.selectedID, let shape = model.document.annotations.first(where: { $0.id == id }) {
                spaceMove = (last, shape)
            }
            return
        }
        if model.tool == .crop {
            switch event.key {
            case .returnKey, .keypadEnter:
                model.applyCrop()
                return
            case .escape:
                cropDrag = nil
                dragStart = nil
                model.cancelCrop()
                return
            case .delete, .forwardDelete:
                model.resetCrop()
                return
            case let key? where key.isArrow && model.cropDraft != nil && event.modifierFlags.intersection([.command, .control]).isEmpty:
                let step = event.modifierFlags.contains(.shift) ? KeyboardArea.fineStep : KeyboardArea.step
                let offset = key.arrow(step: step) ?? (right: 0, up: 0)
                stepCrop(right: offset.right, up: offset.up, resizing: event.modifierFlags.contains(.option), announcing: !event.isARepeat)
                return
            default:
                break
            }
        }
        if event.key == .returnKey || event.key == .keypadEnter, event.modifierFlags.intersection([.command, .control, .option, .shift]).isEmpty,
           !event.isARepeat, let id = model.selectedID, editStickerText(of: id) {
            return
        }
        if event.key?.isDelete == true {
            model.deleteSelection()
            return
        }
        if event.key == .escape {
            if dragStart != nil, resizeHandle == nil, !movedSinceMouseDown {
                draft = nil
                dragStart = nil
                viewportDidChange()
                return
            }
            model.selectedID = nil
            return
        }
        let modifiers = event.modifierFlags.intersection([.command, .control, .option])
        if modifiers.isEmpty, model.selectedID != nil, let key = event.key, let direction = Self.nudgeDirections[key] {
            model.nudgeSelection(direction, large: event.modifierFlags.contains(.shift), repeated: event.isARepeat)
            return
        }
        if modifiers.isEmpty, EditorToolbarLayout.opensStickers(event.charactersIgnoringModifiers) {
            model.openStickerPicker()
            return
        }
        if modifiers.isEmpty, let tool = event.charactersIgnoringModifiers.flatMap(EditorTool.init(key:)) {
            model.tool = tool
            return
        }
        super.keyDown(with: event)
    }

    override func flagsChanged(with event: NSEvent) {
        if resizeHandle != nil, movedSinceMouseDown, panPoint == nil, let last = lastPoint {
            dragSelection(to: last, from: last, modifiers: event.modifierFlags)
        }
        super.flagsChanged(with: event)
    }

    override func keyUp(with event: NSEvent) {
        guard event.key == .space else {
            super.keyUp(with: event)
            return
        }
        if let spaceMove, let last = lastPoint {
            resizeStart?.offset(by: CGVector(dx: last.x - spaceMove.origin.x, dy: last.y - spaceMove.origin.y))
            self.spaceMove = nil
            return
        }
        spaceHeld = false
        if panPoint == nil {
            restingCursor.set()
        }
    }

    override func resignFirstResponder() -> Bool {
        releaseSpace()
        return super.resignFirstResponder()
    }

    func releaseSpace() {
        if spaceHeld {
            spaceHeld = false
            restingCursor.set()
        }
    }

    private var annotationElements: [UUID: AnnotationAccessibilityElement] = [:]

    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .group }
    override func accessibilityLabel() -> String? { String(localized: "Canvas") }

    override func accessibilityChildren() -> [Any]? {
        var crop: [Any] = []
        if model.tool == .crop, let draft = model.cropDraft {
            cropElement.setAccessibilityParent(self)
            cropElement.setAccessibilityValue(cropSizeText)
            cropElement.setAccessibilityFrame(NSAccessibility.screenRect(fromView: self, rect: viewRect(draft)))
            crop = [cropElement]
        }
        return crop + (annotationChildren() ?? [])
    }

    private func annotationChildren() -> [Any]? {
        let visible = model.layers.filter { !$0.isHidden }
        annotationElements = visible.reduce(into: [:]) { elements, annotation in
            let element = annotationElements[annotation.id] ?? AnnotationAccessibilityElement(id: annotation.id) { [weak self] id in
                self?.model.selectLayers([id])
            }
            element.setAccessibilityParent(self)
            element.setAccessibilityCustomActions(annotation.takesStickerText ? [NSAccessibilityCustomAction(name: String(localized: "Edit Text")) { [weak self] in
                self?.editStickerText(of: annotation.id) ?? false
            }] : [])
            element.setAccessibilityLabel(annotation.layerName)
            element.setAccessibilityRoleDescription(annotation.accessibilityKind)
            element.setAccessibilityValue(Self.accessibilityText(of: annotation))
            element.setAccessibilitySelected(model.selectedIDs.contains(annotation.id))
            element.setAccessibilityFrame(NSAccessibility.screenRect(fromView: self, rect: viewRect(annotation.bounds)))
            elements[annotation.id] = element
        }
        return visible.compactMap { annotationElements[$0.id] }
    }

    override func accessibilitySelectedChildren() -> [Any]? {
        _ = annotationChildren()
        return model.selectedIDs.compactMap { annotationElements[$0] }
    }

    private static func accessibilityText(of annotation: Annotation) -> String? {
        switch annotation.kind {
        case let .text(string, _, _), let .note(string, _): string
        case .arrow, .line, .shape, .highlight, .pixelate, .blur, .spotlight, .counter, .freehand, .marker, .image: nil
        }
    }

    func zoomIn() {
        zoom(to: Viewport.zoom(after: currentZoom), about: CGPoint(x: bounds.midX, y: bounds.midY))
    }

    func zoomOut() {
        zoom(to: Viewport.zoom(before: currentZoom), about: CGPoint(x: bounds.midX, y: bounds.midY))
    }

    func zoomToActualSize() {
        zoom(to: 1, about: CGPoint(x: bounds.midX, y: bounds.midY))
    }

    func zoomToFit() {
        zoomedViewport = nil
        viewportDidChange()
    }

    private var currentZoom: CGFloat { viewport.zoom(pixelsPerPoint: model.scale) }

    private func zoom(to zoom: CGFloat, about point: CGPoint) {
        guard zoom != currentZoom else {
            return
        }
        zoomedViewport = clamped(viewport.zoomed(to: Viewport.scale(forZoom: zoom, pixelsPerPoint: model.scale), about: point))
        viewportDidChange()
    }

    private func pan(by offset: CGVector) {
        guard zoomedViewport != nil else {
            return
        }
        zoomedViewport = clamped(viewport.panned(by: offset))
        viewportDidChange()
    }

    override func magnify(with event: NSEvent) {
        let fit = fitViewport.zoom(pixelsPerPoint: model.scale)
        zoom(to: Viewport.clampedZoom(currentZoom * (1 + event.magnification), fit: fit), about: convert(event.locationInWindow, from: nil))
    }

    override func smartMagnify(with event: NSEvent) {
        if currentZoom == 1 {
            zoomToFit()
        } else {
            zoom(to: 1, about: convert(event.locationInWindow, from: nil))
        }
    }

    override func scrollWheel(with event: NSEvent) {
        if event.modifierFlags.contains(.command) || event.modifierFlags.contains(.control) {
            let fit = fitViewport.zoom(pixelsPerPoint: model.scale)
            let perUnit: CGFloat = event.hasPreciseScrollingDeltas ? 0.01 : 0.1
            let target = currentZoom * exp(event.scrollingDeltaY * perUnit)
            zoom(to: Viewport.clampedZoom(target, fit: fit), about: convert(event.locationInWindow, from: nil))
            return
        }
        guard zoomedViewport != nil else {
            super.scrollWheel(with: event)
            return
        }
        let step: CGFloat = event.hasPreciseScrollingDeltas ? 1 : 10
        if event.modifierFlags.contains(.shift), event.scrollingDeltaX == 0 {
            pan(by: CGVector(dx: event.scrollingDeltaY * step, dy: 0))
            return
        }
        pan(by: CGVector(dx: event.scrollingDeltaX * step, dy: event.scrollingDeltaY * step))
    }

    private func viewportDidChange() {
        let zoom = currentZoom
        if model.zoom != zoom {
            model.zoom = zoom
        }
        layoutTextField()
        updateStyleBar()
        onImageRectChange?(imageRect)
        needsDisplay = true
    }

    private func updateStyleBar() {
        let dragging = dragStart != nil && (draft != nil || movedSinceMouseDown || cropDrag != nil)
        if model.isCanvasDragging != dragging {
            model.isCanvasDragging = dragging
        }
        let mark = (editingPaper ?? editedText ?? model.selection).flatMap { annotation -> CGRect? in
            let bounds = annotation.handleReach(tolerance: handleTolerance)
            guard !bounds.isNull else {
                return nil
            }
            let outline = viewRect(bounds.insetBy(dx: -annotation.lineWidth / 2, dy: -annotation.lineWidth / 2))
            return outline.insetBy(dx: -StyleBarPlacement.markPadding, dy: -StyleBarPlacement.markPadding)
        }
        if model.styleBarMark != mark {
            model.styleBarMark = mark
        }
    }

    private func textBox(from start: CGPoint, to end: CGPoint) -> CGRect? {
        TextLayout.box(from: start, to: end, fontSize: model.fontSize, threshold: Self.dragThreshold / viewScale)
    }

    private var textBoxDraft: CGRect? {
        guard model.tool == .text, textField == nil, pressedText == nil, resizeHandle == nil, let start = dragStart, let end = lastPoint else {
            return nil
        }
        return textBox(from: start, to: end)
    }

    private func beginText(at point: CGPoint, box: CGSize? = nil, editing existing: Annotation? = nil, caretAt click: CGPoint? = nil) {
        if let existing {
            editingText = existing
        } else {
            let size = model.fontSize
            var text = Annotation(kind: .text("", origin: point, fontSize: size), color: model.nextColor, lineWidth: size / Annotation.textSizePerLineWidth)
            text.alignment = model.alignment
            text.textWidth = box?.width
            text.textBoxHeight = box?.height
            editingText = text
        }
        dragStart = nil
        guard let editingText else {
            return
        }
        let field = makeField(for: editingText)
        field.isBordered = false
        field.drawsBackground = true
        field.backgroundColor = NSColor.white.withAlphaComponent(0.6)
        if editingText.textWidth != nil {
            field.usesSingleLineMode = false
            field.cell?.wraps = true
            field.cell?.isScrollable = false
            field.maximumNumberOfLines = 0
            field.lineBreakMode = .byWordWrapping
        }
        addSubview(field)
        textField = field
        layoutTextField()
        window?.makeFirstResponder(field)
        if let click {
            field.placeCaret(at: click)
        }
        syncEditing()
    }

    private func makeField(for annotation: Annotation) -> RunsTextField {
        let field = RunsTextField(annotation: annotation)
        field.focusRingType = .none
        field.delegate = self
        field.onFinish = { [weak self] in self?.commitText() }
        field.onSelectionChange = { [weak self] in self?.syncEditing() }
        field.onSizesChange = { [weak self] in
            self?.syncEditing()
            self?.layoutTextField()
        }
        return field
    }

    private func syncEditing() {
        if let edited = editedText, edited != editingText {
            editingText = edited
        }
        if model.editingSelection != textField?.selection {
            model.editingSelection = textField?.selection
        }
    }

    private func restyleField(_ field: RunsTextField, as text: Annotation, color: RGBA) {
        if let runs = text.textRuns {
            field.setSizes(runs)
        }
        field.restyle(
            emptySize: text.textSize ?? 12, color: NSColor(srgbRed: color.r, green: color.g, blue: color.b, alpha: 1),
            alignment: text.alignment.textAlignment, viewScale: viewScale
        )
    }

    private func layoutTextField() {
        if case .note = editingText?.kind {
            layoutNoteField()
            return
        }
        guard let field = textField, let text = editingText, case let .text(_, textOrigin, fontSize) = text.kind else {
            return
        }
        restyleField(field, as: text, color: text.color)
        let layout = TextLayout(string: field.text, fontSize: fontSize, color: text.color, width: text.textWidth, runs: field.sizes)
        let size = TextLayout.boxSize(text: layout.size, minHeight: text.textBoxHeight)
        let box = TextLayout.borderlessFieldFrame(around: viewRect(CGRect(origin: textOrigin, size: size)))
        guard text.textWidth == nil else {
            field.frame = box
            needsDisplay = true
            return
        }
        field.frame = TextLayout.fieldFrame(unwrapping: box, isEmpty: field.text.isEmpty, alignment: text.alignment, minWidth: 240)
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        (control as? RunsTextField)?.perform(commandSelector, in: textView) ?? false
    }

    func controlTextDidChange(_ notification: Notification) {
        syncEditing()
        layoutTextField()
        updateStyleBar()
    }

    var isEditingText: Bool { textField != nil }

    private func commitText() {
        stickerTextField?.commitNow()
        guard let edited = editedText else {
            return
        }
        removeTextField()
        model.commitText(edited)
    }

    private var editedText: Annotation? {
        guard var text = editingText, let field = textField else {
            return nil
        }
        text.setText(field.text, runs: field.sizes)
        return text
    }

    private func newNote(id: UUID, from start: CGPoint, to end: CGPoint) -> Annotation {
        AnnotationDraft.note(id: id, from: start, to: end, style: model.draftStyle)
    }

    private var editingPaper: Annotation? {
        guard let note = editedText, let frame = note.noteLayout?.frame else {
            return nil
        }
        var paper = Annotation(id: note.id, kind: .note("", rect: frame), color: note.color, lineWidth: note.lineWidth)
        paper.pointerTip = note.pointerTip
        paper.calloutOutline = note.calloutOutline
        return paper
    }

    private func beginStickerText(_ annotation: Annotation) {
        guard let sticker = annotation.sticker, case let .shot(shot) = sticker.source, let label = sticker.label else {
            return
        }
        dragStart = nil
        model.selectedID = annotation.id
        let id = annotation.id
        let field = StickerTextField(
            text: label, placeholder: shot.defaultLabel,
            place: { [weak self] typed in
                guard let self, let shown = StickerArt.label(of: sticker, showing: typed, in: annotation.bounds) else {
                    return nil
                }
                return (shown, self.viewRect(shown.box))
            },
            commit: { [weak self] typed in self?.model.setStickerText(typed, of: id) },
            close: { [weak self] in self?.endStickerText() }
        )
        addSubview(field)
        stickerTextField = field
        relabellingID = id
        needsDisplay = true
        field.begin(in: window)
    }

    private func editStickerText(of id: UUID) -> Bool {
        guard textField == nil, stickerTextField == nil, let annotation = model.document.annotations.first(where: { $0.id == id }), annotation.takesStickerText else {
            return false
        }
        beginStickerText(annotation)
        return true
    }

    private func endStickerText() {
        stickerTextField?.removeFromSuperview()
        stickerTextField = nil
        relabellingID = nil
        needsDisplay = true
        window?.makeFirstResponder(self)
    }

    private func beginNote(_ note: Annotation, caretAt click: CGPoint? = nil) {
        guard case .note = note.kind, note.noteLayout != nil else {
            return
        }
        dragStart = nil
        editingText = note
        let field = makeField(for: note)
        field.isBordered = false
        field.drawsBackground = false
        field.usesSingleLineMode = false
        field.cell?.wraps = true
        field.cell?.isScrollable = false
        field.maximumNumberOfLines = 0
        field.lineBreakMode = .byWordWrapping
        field.placeholderString = String(localized: "Note")
        addSubview(field)
        textField = field
        layoutNoteField()
        window?.makeFirstResponder(field)
        if let click {
            field.placeCaret(at: click)
        }
        syncEditing()
    }

    private func layoutNoteField() {
        guard let field = textField, let note = editingText, let ink = note.noteLayout?.ink else {
            return
        }
        restyleField(field, as: note, color: ink)
        guard let layout = editedText?.noteLayout else {
            return
        }
        field.frame = TextLayout.borderlessFieldFrame(around: viewRect(layout.alignedTextRect))
        needsDisplay = true
    }

    private func removeTextField() {
        let field = textField
        let editedID = editingText?.id
        textField = nil
        editingText = nil
        model.editingSelection = nil
        needsDisplay = true
        field?.delegate = nil
        field?.removeFromSuperview()
        window?.makeFirstResponder(self)
        if model.tool == .select, let editedID, model.document.annotations.contains(where: { $0.id == editedID }) {
            model.selectedID = editedID
        }
    }
}

extension NSView {
    func drawRadiusLabel(_ radius: CGFloat, near point: CGPoint) {
        let text = NSAttributedString(string: String(localized: "Radius \(Int(radius.rounded()))"), attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: Preferences().textSize.points(11), weight: .semibold),
            .foregroundColor: NSColor.white,
        ])
        let size = text.size()
        var chip = CGRect(x: point.x + 12, y: point.y + 12, width: (size.width + 12).rounded(), height: (size.height + 6).rounded())
        if chip.maxX > bounds.maxX {
            chip.origin.x = point.x - 12 - chip.width
        }
        if chip.maxY > bounds.maxY {
            chip.origin.y = point.y - 12 - chip.height
        }
        Theme.inkNS.withAlphaComponent(0.9).setFill()
        NSBezierPath(roundedRect: chip, xRadius: 4, yRadius: 4).fill()
        text.draw(at: CGPoint(x: chip.minX + 6, y: chip.minY + 3))
    }
}

extension NSPasteboard.PasteboardType {
    static let shotSticker = NSPasteboard.PasteboardType("dev.lorcan.shot.sticker")
}

extension EditorCanvasView: @preconcurrency NSTextInputClient {
    func insertText(_ string: Any, replacementRange: NSRange) {
        let text = (string as? NSAttributedString)?.string ?? string as? String ?? ""
        guard textField == nil, let sticker = Sticker.Source.emoji(typed: text) else {
            return
        }
        model.placeSticker(sticker)
    }

    func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {}

    func unmarkText() {}

    func selectedRange() -> NSRange { NSRange(location: NSNotFound, length: 0) }

    func markedRange() -> NSRange { NSRange(location: NSNotFound, length: 0) }

    func hasMarkedText() -> Bool { false }

    func attributedSubstring(forProposedRange range: NSRange, actualRange: NSRangePointer?) -> NSAttributedString? { nil }

    func validAttributesForMarkedText() -> [NSAttributedString.Key] { [] }

    func firstRect(forCharacterRange range: NSRange, actualRange: NSRangePointer?) -> NSRect {
        window?.convertToScreen(convert(bounds, to: nil)) ?? .zero
    }

    func characterIndex(for point: NSPoint) -> Int { NSNotFound }
}

private final class AnnotationAccessibilityElement: NSAccessibilityElement {
    let id: UUID
    private let select: (UUID) -> Void

    init(id: UUID, select: @escaping (UUID) -> Void) {
        self.id = id
        self.select = select
        super.init()
        setAccessibilityRole(.image)
        setAccessibilityEnabled(true)
    }

    override func accessibilityPerformPress() -> Bool {
        select(id)
        return true
    }
}
