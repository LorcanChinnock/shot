import AppKit
import QuartzCore
import ShotCore

@MainActor
enum ViewfinderSnap {
    private static var panel: NSPanel?
    private static var closeTask: Task<Void, Never>?
    private static let margin: CGFloat = 18
    private static let spread: CGFloat = 14
    private static let hold: TimeInterval = 0.18

    static func play(over frame: CGRect, corners: CornerRadii, beneath cover: NSWindow? = nil) {
        guard let screen = NSScreen.screens.max(by: { area($0.frame.intersection(frame)) < area($1.frame.intersection(frame)) }) else {
            return
        }
        let visible = frame.intersection(screen.frame)
        guard visible.width >= 24, visible.height >= 24 else {
            return
        }
        let reduced = Motion.reduced
        closeTask?.cancel()
        panel?.close()
        let panel = makePanel(frame: visible.insetBy(dx: -margin, dy: -margin))
        self.panel = panel
        let capture = CGRect(origin: CGPoint(x: margin, y: margin), size: visible.size)
        let length = panel.contentView.map { animate(in: $0, capture: capture, corners: corners.clipped(from: frame, to: visible), reduced: reduced) } ?? 0
        if let cover {
            panel.level = cover.level
            panel.order(.below, relativeTo: cover.windowNumber)
        } else {
            panel.orderFrontRegardless()
        }
        closeTask = Task {
            try? await Task.sleep(for: .seconds(length + 0.05))
            guard !Task.isCancelled else {
                return
            }
            panel.close()
            if self.panel === panel {
                self.panel = nil
            }
        }
    }

    private static func area(_ rect: CGRect) -> CGFloat {
        rect.isNull ? 0 : rect.width * rect.height
    }

    private static func makePanel(frame: CGRect) -> NSPanel {
        let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.isReleasedWhenClosed = false
        let view = NSView(frame: CGRect(origin: .zero, size: frame.size))
        view.wantsLayer = true
        panel.contentView = view
        return panel
    }

    private static func animate(in view: NSView, capture: CGRect, corners: CornerRadii, reduced: Bool) -> TimeInterval {
        guard let root = view.layer else {
            return 0
        }
        let snap = Moment.viewfinderSnap.duration
        let fade = Moment.reducedFade
        let arrive = reduced ? fade : snap
        let length = arrive + hold + fade
        let scale = view.window?.backingScaleFactor ?? 2

        let flash = CAShapeLayer()
        flash.frame = root.bounds
        flash.path = corners.outline(of: capture)
        flash.fillColor = NSColor.white.cgColor
        flash.contentsScale = scale
        flash.opacity = 0
        root.addSublayer(flash)

        let brackets = CALayer()
        brackets.frame = root.bounds
        brackets.opacity = 0
        root.addSublayer(brackets)

        for corner in CornerRadii.Corner.allCases {
            let path = corners.bracket(at: corner, of: capture)
            let inward = corner.inward
            let bracket = CALayer()
            bracket.frame = root.bounds
            for (color, width) in [(NSColor.white.withAlphaComponent(0.9), CGFloat(7)), (NSColor(white: 0.086, alpha: 1), CGFloat(4))] {
                let shape = CAShapeLayer()
                shape.frame = root.bounds
                shape.path = path
                shape.fillColor = nil
                shape.strokeColor = color.cgColor
                shape.lineWidth = width
                shape.lineCap = .round
                shape.lineJoin = .round
                shape.contentsScale = scale
                bracket.addSublayer(shape)
            }
            brackets.addSublayer(bracket)
            guard !reduced else {
                continue
            }
            let snapIn = CAKeyframeAnimation(keyPath: "transform")
            snapIn.values = [-spread, 2, 0].map { inset in
                NSValue(caTransform3D: CATransform3DMakeTranslation(inward.dx * inset, inward.dy * inset, 0))
            }
            snapIn.keyTimes = [0, 0.6, 1]
            snapIn.timingFunctions = [CAMediaTimingFunction(name: .easeOut), CAMediaTimingFunction(name: .easeInEaseOut)]
            snapIn.duration = snap
            bracket.add(snapIn, forKey: "snap")
        }

        let appear = CAKeyframeAnimation(keyPath: "opacity")
        let shown = reduced ? fade : snap * 0.45
        appear.values = [0, 1, 1, 0]
        appear.keyTimes = [0, shown / length, (arrive + hold) / length, 1].map { NSNumber(value: $0) }
        appear.duration = length
        appear.fillMode = .forwards
        appear.isRemovedOnCompletion = false
        brackets.add(appear, forKey: "appear")

        if !reduced {
            let glow = CAKeyframeAnimation(keyPath: "opacity")
            let peak = snap * 0.6
            glow.values = [0, 0.3, 0]
            glow.keyTimes = [0, NSNumber(value: peak / (peak + 0.15)), 1]
            glow.duration = peak + 0.15
            flash.add(glow, forKey: "flash")
        }
        return length
    }
}
