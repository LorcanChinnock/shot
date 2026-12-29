import AppKit
import ShotCore

@MainActor
protocol ZoomingCanvas: NSView {
    var viewport: Viewport { get }
    var pixelsPerPoint: CGFloat { get }
    var zoomRange: ClosedRange<CGFloat> { get }
    var canPan: Bool { get }
    var restingCursor: NSCursor { get }
    var panPoint: CGPoint? { get set }
    func show(_ viewport: Viewport)
    func zoomToFit()
}

extension ZoomingCanvas {
    var currentZoom: CGFloat { viewport.zoom(pixelsPerPoint: pixelsPerPoint) }

    private var centre: CGPoint { CGPoint(x: bounds.midX, y: bounds.midY) }

    func zoomIn() {
        zoom(to: Viewport.zoom(after: currentZoom), about: centre)
    }

    func zoomOut() {
        zoom(to: Viewport.zoom(before: currentZoom), about: centre)
    }

    func zoomToActualSize() {
        zoom(to: 1, about: centre)
    }

    func magnifyCanvas(with event: NSEvent) {
        zoom(to: currentZoom * (1 + event.magnification), about: convert(event.locationInWindow, from: nil))
    }

    func smartMagnifyCanvas(with event: NSEvent) {
        if abs(currentZoom - 1) < 0.001 {
            zoomToFit()
        } else {
            zoom(to: 1, about: convert(event.locationInWindow, from: nil))
        }
    }

    func scrollCanvas(with event: NSEvent) -> Bool {
        if !event.modifierFlags.isDisjoint(with: [.command, .control]) {
            let perUnit: CGFloat = event.hasPreciseScrollingDeltas ? 0.01 : 0.1
            zoom(to: currentZoom * exp(event.scrollingDeltaY * perUnit), about: convert(event.locationInWindow, from: nil))
            return true
        }
        guard canPan else {
            return false
        }
        let step: CGFloat = event.hasPreciseScrollingDeltas ? 1 : 10
        if event.modifierFlags.contains(.shift), event.scrollingDeltaX == 0 {
            pan(by: CGVector(dx: event.scrollingDeltaY * step, dy: 0))
        } else {
            pan(by: CGVector(dx: event.scrollingDeltaX * step, dy: event.scrollingDeltaY * step))
        }
        return true
    }

    func beginPan(_ event: NSEvent) {
        panPoint = convert(event.locationInWindow, from: nil)
        NSCursor.closedHand.set()
    }

    func continuePan(_ event: NSEvent) {
        guard let from = panPoint else {
            return
        }
        let point = convert(event.locationInWindow, from: nil)
        pan(by: CGVector(dx: point.x - from.x, dy: point.y - from.y))
        panPoint = point
    }

    func endPan() {
        panPoint = nil
        restingCursor.set()
    }

    private func zoom(to target: CGFloat, about point: CGPoint) {
        let zoom = min(max(target, zoomRange.lowerBound), zoomRange.upperBound)
        guard zoom != currentZoom else {
            return
        }
        show(viewport.zoomed(to: Viewport.scale(forZoom: zoom, pixelsPerPoint: pixelsPerPoint), about: point))
    }

    private func pan(by offset: CGVector) {
        if canPan {
            show(viewport.panned(by: offset))
        }
    }
}
