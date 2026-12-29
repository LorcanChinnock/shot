import AppKit
import ShotCore
import SwiftUI

struct PinPicture: NSViewRepresentable {
    let view: PinPictureView
    let resizes: Bool

    func makeNSView(context: Context) -> PinPictureView { view }

    func updateNSView(_ view: PinPictureView, context: Context) {
        view.resizes = resizes
    }
}

final class PinPictureView: NSView, ZoomingCanvas {
    var onResize: (PinPlacement, RegionHandle, CGVector, Bool) -> Void = { _, _, _, _ in }
    var onResizing: (Bool) -> Void = { _ in }
    var resizes = true {
        didSet {
            if resizes != oldValue {
                window?.invalidateCursorRects(for: self)
            }
        }
    }
    var spaceHeld = false {
        didSet {
            if spaceHeld != oldValue {
                window?.invalidateCursorRects(for: self)
                if panPoint == nil {
                    restingCursor.set()
                }
            }
        }
    }

    var panPoint: CGPoint?
    let pixelsPerPoint: CGFloat = 1
    let canPan = true
    private let size: CGSize
    private let backdrop: NSColor?
    private let document: PinDocumentView
    private var picture: CGRect
    private var growingSides: [RegionHandle] = []
    private var drag: (handle: RegionHandle, pointer: CGPoint, start: PinPlacement)?

    init(image: CGImage, size: CGSize, opening: CGSize, backdrop: NSColor?) {
        self.size = size
        self.backdrop = backdrop
        document = PinDocumentView(image: image, size: size)
        picture = PinPlacement(frame: CGRect(origin: .zero, size: opening), image: size).picture
        super.init(frame: CGRect(origin: .zero, size: opening))
        wantsLayer = true
        clipsToBounds = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        addSubview(document)
        layOut()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override var isFlipped: Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override var wantsUpdateLayer: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateLayer() {
        layer?.backgroundColor = backdrop?.cgColor
    }

    var placement: PinPlacement? {
        window.map { PinPlacement(frame: $0.frame, picture: shown.picture) }
    }

    func show(_ placement: PinPlacement, whileResizing resize: () -> Void) {
        picture = placement.picture
        resize()
        window?.layoutIfNeeded()
        layOut()
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        layOut()
    }

    private func layOut() {
        if !bounds.isEmpty {
            document.frame = viewport.viewRect(CGRect(origin: .zero, size: size))
            let sides = RegionHandle.allCases.filter(shown.hidesPicture)
            if sides != growingSides {
                growingSides = sides
                window?.invalidateCursorRects(for: self)
            }
        }
    }

    private var shown: PinPlacement {
        PinPlacement(frame: bounds, showing: size, through: PinPlacement(frame: bounds, picture: picture).viewport(of: size))
    }

    var viewport: Viewport { shown.viewport(of: size) }

    var zoomRange: ClosedRange<CGFloat> {
        let fill = PinPlacement.fillScale(of: size, in: bounds.size)
        return fill...max(Viewport.maxZoom, fill)
    }

    var restingCursor: NSCursor { spaceHeld ? .openHand : .arrow }

    func show(_ viewport: Viewport) {
        picture = PinPlacement(frame: bounds, showing: size, through: viewport).picture
        layOut()
    }

    func zoomToFit() {
        show(viewport.zoomed(to: zoomRange.lowerBound, about: CGPoint(x: bounds.midX, y: bounds.midY)))
    }

    override func magnify(with event: NSEvent) { magnifyCanvas(with: event) }
    override func smartMagnify(with event: NSEvent) { smartMagnifyCanvas(with: event) }
    override func scrollWheel(with event: NSEvent) { _ = scrollCanvas(with: event) }

    override func mouseDown(with event: NSEvent) {
        guard panPoint == nil, let window, let placement else {
            return
        }
        if spaceHeld {
            beginPan(event)
            return
        }
        let point = convert(event.locationInWindow, from: nil)
        let handle = resizes ? PinResize.handle(at: CGPoint(x: point.x, y: bounds.height - point.y), in: bounds.size) : .move
        guard handle != .move else {
            window.performDrag(with: event)
            return
        }
        drag = (handle, NSEvent.mouseLocation, placement)
        window.disableCursorRects()
        cursor(for: handle).set()
        onResizing(true)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let drag else {
            continuePan(event)
            return
        }
        let pointer = NSEvent.mouseLocation
        let delta = CGVector(dx: pointer.x - drag.pointer.x, dy: pointer.y - drag.pointer.y)
        onResize(drag.start, drag.handle, delta, event.modifierFlags.contains(.shift))
    }

    override func mouseUp(with event: NSEvent) {
        if panPoint != nil {
            endPan()
        }
        if drag != nil {
            drag = nil
            window?.enableCursorRects()
            window?.invalidateCursorRects(for: self)
            onResizing(false)
        }
    }

    override func otherMouseDown(with event: NSEvent) {
        guard event.buttonNumber == 2, drag == nil, panPoint == nil else {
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

    override func resetCursorRects() {
        guard resizes, !spaceHeld else {
            addCursorRect(bounds, cursor: restingCursor)
            return
        }
        for handle in RegionHandle.allCases {
            for zone in PinResize.zones(of: handle, in: bounds.size) {
                let flipped = CGRect(x: zone.minX, y: bounds.height - zone.maxY, width: zone.width, height: zone.height)
                addCursorRect(flipped, cursor: cursor(for: handle))
            }
        }
    }

    private func cursor(for handle: RegionHandle) -> NSCursor {
        guard let position = handle.resizePosition else {
            return restingCursor
        }
        let side = [.left, .right, .top, .bottom].contains(handle)
        return .frameResize(position: position, directions: side && !growingSides.contains(handle) ? .inward : .all)
    }
}

private final class PinDocumentView: NSView {
    private let image: CGImage

    init(image: CGImage, size: CGSize) {
        self.image = image
        super.init(frame: CGRect(origin: .zero, size: size))
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.contentsGravity = .resize
        layer?.minificationFilter = .trilinear
        layer?.contents = image
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override var mouseDownCanMoveWindow: Bool { false }
}

struct PinBarSurface: NSViewRepresentable {
    let picture: PinPictureView
    let pressed: () -> Void

    func makeNSView(context: Context) -> NSView { SurfaceView(picture: picture, pressed: pressed) }
    func updateNSView(_ view: NSView, context: Context) {}

    private final class SurfaceView: NSView {
        private let picture: PinPictureView
        private let pressed: () -> Void

        init(picture: PinPictureView, pressed: @escaping () -> Void) {
            self.picture = picture
            self.pressed = pressed
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) is not supported")
        }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            pressed()
            picture.mouseDown(with: event)
        }

        override func mouseDragged(with event: NSEvent) { picture.mouseDragged(with: event) }
        override func mouseUp(with event: NSEvent) { picture.mouseUp(with: event) }
        override func otherMouseDown(with event: NSEvent) { picture.otherMouseDown(with: event) }
        override func otherMouseDragged(with event: NSEvent) { picture.otherMouseDragged(with: event) }
        override func otherMouseUp(with event: NSEvent) { picture.otherMouseUp(with: event) }
        override func scrollWheel(with event: NSEvent) { picture.scrollWheel(with: event) }
        override func magnify(with event: NSEvent) { picture.magnify(with: event) }
        override func smartMagnify(with event: NSEvent) { picture.smartMagnify(with: event) }
    }
}

private extension RegionHandle {
    var resizePosition: NSCursor.FrameResizePosition? {
        switch self {
        case .move: nil
        case .topLeft: .topLeft
        case .top: .top
        case .topRight: .topRight
        case .right: .right
        case .bottomRight: .bottomRight
        case .bottom: .bottom
        case .bottomLeft: .bottomLeft
        case .left: .left
        }
    }
}
