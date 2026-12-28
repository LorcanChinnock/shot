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

final class PinPictureView: NSScrollView {
    var onResize: (PinPlacement, RegionHandle, CGVector) -> Void = { _, _, _ in }
    var onResizing: (Bool) -> Void = { _ in }
    var resizes = true {
        didSet {
            if resizes != oldValue {
                window?.invalidateCursorRects(for: self)
            }
        }
    }

    private(set) var picture = PinPlacement.whole
    private let document: PinDocumentView
    private var drag: (handle: RegionHandle, pointer: CGPoint, start: PinPlacement)?
    private var isApplying = false
    private var zoomTarget: CGFloat?
    private var zoomCentre = CGPoint.zero

    init(image: CGImage, size: CGSize, backdrop: NSColor?) {
        document = PinDocumentView(image: image, size: size)
        super.init(frame: CGRect(origin: .zero, size: size))
        drawsBackground = backdrop != nil
        if let backdrop {
            backgroundColor = backdrop
        }
        borderType = .noBorder
        automaticallyAdjustsContentInsets = false
        usesPredominantAxisScrolling = false
        allowsMagnification = true
        documentView = document
        contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(clipMoved), name: NSView.boundsDidChangeNotification, object: contentView)
        NotificationCenter.default.addObserver(self, selector: #selector(pinchStarted), name: NSScrollView.willStartLiveMagnifyNotification, object: self)
        apply()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    var placement: PinPlacement? {
        window.map { PinPlacement(frame: $0.frame, picture: picture).filled }
    }

    func show(_ picture: CGRect, whileResizing resize: () -> Void) {
        zoomTarget = nil
        self.picture = picture
        resize()
        window?.layoutIfNeeded()
        apply()
    }

    override func setFrameSize(_ newSize: NSSize) {
        let changed = newSize != frame.size
        isApplying = true
        super.setFrameSize(newSize)
        isApplying = false
        if changed {
            apply()
        }
    }

    private func apply() {
        let size = frame.size
        guard size.width > 0, size.height > 0 else {
            return
        }
        isApplying = true
        defer { isApplying = false }
        let least = max(size.width / document.frame.width, size.height / document.frame.height)
        let shown = max(least, size.width * picture.width / document.frame.width)
        maxMagnification = max(maxMagnification, least * PinResize.maxZoom, shown)
        minMagnification = least
        maxMagnification = max(least * PinResize.maxZoom, shown)
        magnification = shown
        contentView.scroll(to: CGPoint(x: -picture.minX * size.width / shown, y: -picture.minY * size.height / shown))
        reflectScrolledClipView(contentView)
    }

    @objc private func clipMoved() {
        let seen = contentView.bounds
        guard !isApplying, seen.width > 0, seen.height > 0 else {
            return
        }
        picture = CGRect(
            x: -seen.minX / seen.width, y: -seen.minY / seen.height,
            width: document.frame.width / seen.width, height: document.frame.height / seen.height
        )
    }

    @objc private dynamic var zoomLevel: CGFloat {
        get { magnification }
        set {
            if zoomTarget != nil {
                setMagnification(newValue, centeredAt: zoomCentre)
            }
        }
    }

    override class func defaultAnimation(forKey key: NSAnimatablePropertyKey) -> Any? {
        key == #keyPath(zoomLevel) ? CABasicAnimation() : super.defaultAnimation(forKey: key)
    }

    @objc private func pinchStarted() {
        zoomTarget = nil
    }

    func zoom(by factor: CGFloat, around windowPoint: CGPoint? = nil, animated: Bool = false) {
        let target = min(max((zoomTarget ?? magnification) * factor, minMagnification), maxMagnification)
        let centre = windowPoint.map { contentView.convert($0, from: nil) } ?? CGPoint(x: contentView.bounds.midX, y: contentView.bounds.midY)
        guard animated, !Motion.reduced else {
            zoomTarget = nil
            setMagnification(target, centeredAt: centre)
            return
        }
        zoomCentre = centre
        zoomTarget = target
        NSAnimationContext.runAnimationGroup { _ in
            animator().zoomLevel = target
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                if self?.zoomTarget == target {
                    self?.zoomTarget = nil
                }
            }
        }
    }

    private func toggleZoom(at windowPoint: CGPoint) {
        let current = zoomTarget ?? magnification
        zoom(by: current > minMagnification * 1.01 ? minMagnification / current : PinResize.closeUp, around: windowPoint, animated: true)
    }

    override func smartMagnify(with event: NSEvent) {
        toggleZoom(at: event.locationInWindow)
    }

    override func mouseDown(with event: NSEvent) {
        guard let window, let placement else {
            return
        }
        let handle = resizes ? PinResize.handle(at: convert(event.locationInWindow, from: nil).flipped(isFlipped, in: bounds), in: bounds.size) : .move
        guard handle == .move else {
            drag = (handle, NSEvent.mouseLocation, placement)
            onResizing(true)
            return
        }
        if event.clickCount == 2 {
            toggleZoom(at: event.locationInWindow)
            return
        }
        NSCursor.closedHand.set()
        window.performDrag(with: event)
        window.invalidateCursorRects(for: self)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let drag else {
            return
        }
        let pointer = NSEvent.mouseLocation
        onResize(drag.start, drag.handle, CGVector(dx: pointer.x - drag.pointer.x, dy: pointer.y - drag.pointer.y))
    }

    override func mouseUp(with event: NSEvent) {
        if drag != nil {
            drag = nil
            onResizing(false)
        }
    }

    override func resetCursorRects() {
        guard resizes else {
            addCursorRect(bounds, cursor: .openHand)
            return
        }
        addCursorRect(bounds.insetBy(dx: PinResize.edge, dy: PinResize.edge), cursor: .openHand)
        for handle in RegionHandle.allCases {
            if let position = handle.resizePosition {
                let zone = PinResize.zone(of: handle, in: bounds.size)
                addCursorRect(isFlipped ? zone.flipped(in: bounds) : zone, cursor: .frameResize(position: position, directions: .all))
            }
        }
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

    func makeNSView(context: Context) -> NSView { SurfaceView(picture: picture) }
    func updateNSView(_ view: NSView, context: Context) {}

    private final class SurfaceView: NSView {
        private let picture: PinPictureView

        init(picture: PinPictureView) {
            self.picture = picture
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) is not supported")
        }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            NSCursor.closedHand.set()
            window?.performDrag(with: event)
            window?.invalidateCursorRects(for: self)
        }

        override func scrollWheel(with event: NSEvent) { picture.scrollWheel(with: event) }
        override func magnify(with event: NSEvent) { picture.magnify(with: event) }
        override func smartMagnify(with event: NSEvent) { picture.smartMagnify(with: event) }

        override func resetCursorRects() {
            addCursorRect(bounds, cursor: .openHand)
        }
    }
}

private extension CGPoint {
    func flipped(_ flipped: Bool, in bounds: CGRect) -> CGPoint {
        flipped ? CGPoint(x: x, y: bounds.height - y) : self
    }
}

private extension CGRect {
    func flipped(in bounds: CGRect) -> CGRect {
        CGRect(x: minX, y: bounds.height - maxY, width: width, height: height)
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
