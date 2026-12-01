import AppKit
import ShotCore

@MainActor
final class ClickRings {
    private let panel = ClickRingPanel()
    private let region: CGRect
    private let shouldShow: @MainActor () -> Bool
    private var monitors: [Any] = []

    init(region: CGRect, shouldShow: @escaping @MainActor () -> Bool) {
        self.region = region
        self.shouldShow = shouldShow
    }

    var windowID: CGWindowID { CGWindowID(panel.windowNumber) }

    func start() {
        panel.setFrame(ClickRing.frame(at: CGPoint(x: region.midX, y: region.midY)), display: false)
        panel.orderFrontRegardless()
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.clicked() }
        }) {
            monitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] event in
            MainActor.assumeIsolated { self?.clicked() }
            return event
        }) {
            monitors.append(local)
        }
    }

    func stop() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        panel.orderOut(nil)
    }

    private func clicked() {
        let point = NSEvent.mouseLocation
        guard shouldShow(), ClickRing.shows(at: point, in: region) else {
            return
        }
        panel.ring(at: point)
    }
}

private final class ClickRingPanel: NSPanel {
    private let ring = CALayer()
    private let halo = CAShapeLayer()
    private let accent = CAShapeLayer()
    private let edge = CAShapeLayer()

    init() {
        let size = CGSize(width: ClickRing.extent, height: ClickRing.extent)
        super.init(contentRect: CGRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue + 1)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        let view = NSView(frame: CGRect(origin: .zero, size: size))
        view.wantsLayer = true
        contentView = view
        ring.frame = view.bounds
        ring.opacity = 0
        let centre = CGPoint(x: size.width / 2, y: size.height / 2)
        for (shape, radius) in [(halo, ClickRing.haloRadius), (accent, ClickRing.ringRadius), (edge, ClickRing.diameter / 2 + ClickRing.contrastEdgeWidth / 2)] {
            shape.frame = view.bounds
            shape.fillColor = nil
            shape.path = CGPath(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2), transform: nil)
            ring.addSublayer(shape)
        }
        view.layer?.addSublayer(ring)
    }

    func ring(at point: CGPoint) {
        setFrame(ClickRing.frame(at: point), display: false)
        let scale = backingScaleFactor
        let contrast = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        halo.lineWidth = Theme.inkWidth(ClickRing.haloWidth, scale: scale)
        halo.strokeColor = Theme.yellowNS.withAlphaComponent(contrast ? ClickRing.contrastHaloOpacity : ClickRing.haloOpacity).cgColor
        accent.lineWidth = Theme.inkWidth(ClickRing.ringWidth, scale: scale)
        accent.strokeColor = Theme.yellowNS.withAlphaComponent(ClickRing.ringOpacity).cgColor
        edge.isHidden = !contrast
        edge.lineWidth = Theme.inkWidth(ClickRing.contrastEdgeWidth, scale: scale)
        edge.strokeColor = Theme.inkNS.cgColor
        for shape in [halo, accent, edge] {
            shape.contentsScale = scale
        }
        ring.removeAllAnimations()
        ring.opacity = 0
        let hold = ClickRing.hold
        let fade = Motion.reduced ? 0 : Moment.clickRing.duration
        let animation = CAKeyframeAnimation(keyPath: "opacity")
        animation.values = fade > 0 ? [1, 1, 0] : [1, 1]
        animation.keyTimes = fade > 0 ? [0, NSNumber(value: hold / (hold + fade)), 1] : [0, 1]
        animation.timingFunctions = fade > 0 ? [CAMediaTimingFunction(name: .linear), CAMediaTimingFunction(name: .easeOut)] : nil
        animation.duration = hold + fade
        ring.add(animation, forKey: "click")
        CATransaction.commit()
    }
}
