import AppKit
import ShotCore
import SwiftUI

@MainActor
final class PinController {
    static let shared = PinController()

    private var panels: [PinPanel] = []

    func pin(_ url: URL, styled: Bool = false, from origin: CGRect? = nil, whenRead: (@MainActor () -> Void)? = nil) {
        Task { [weak self] in
            let loaded = await Task.detached { () -> (SendableImage, CGFloat, Bool)? in
                guard let data = try? Data(contentsOf: url), let image = ImageCodec.image(from: data) else {
                    return nil
                }
                return (SendableImage(image), ImageCodec.scale(of: data), styled || image.hasTransparentPixels)
            }.value
            whenRead?()
            guard let self else {
                return
            }
            guard let (image, scale, frameless) = loaded else {
                Toast.error("Couldn't read \(url.lastPathComponent)")
                return
            }
            self.show(image.image, scale: scale, name: url.lastPathComponent, frameless: frameless, from: origin)
        }
    }

    private func show(_ image: CGImage, scale: CGFloat, name: String, frameless: Bool, from origin: CGRect?) {
        let size = CGSize(width: CGFloat(image.width) / max(scale, 1), height: CGFloat(image.height) / max(scale, 1))
        let screen = NSScreen.underPointer ?? NSScreen.screens[0]
        let frame = PinLayout.initialFrame(for: size, in: screen.visibleFrame, index: panels.count)
        let panel = PinPanel(frame: frame, image: size)
        panel.hasShadow = !frameless
        panel.contentView = NSView(hosting: PinView(image: NSImage(cgImage: image, size: size), name: name, frameless: frameless, state: panel.state))
        panel.onClose = { [weak self] in
            Task { @MainActor in
                self?.panels.removeAll { !$0.isVisible }
            }
        }
        panels.append(panel)
        guard let origin else {
            panel.orderFrontRegardless()
            return
        }
        let reduced = Motion.reduced
        if !reduced {
            panel.setFrame(PinLayout.launchFrame(for: frame, from: origin), display: false)
        }
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = reduced ? Moment.reducedFade : Moment.panelArrive.duration
            context.timingFunction = reduced ? CAMediaTimingFunction(name: .easeOut) : Motion.arriveCurve
            panel.animator().alphaValue = 1
            if !reduced {
                panel.animator().setFrame(frame, display: true)
            }
        }
    }
}

@MainActor
@Observable
final class PinState {
    var opacity = PinOpacity.full
    var clickThrough = false
    var hovering = false
    var pointerInside = false
    var isKey = false
    var resizing = false
    var grabbable: RegionHandle?
    var barHeight: CGFloat = 0

    @ObservationIgnored var close: () -> Void = {}
    @ObservationIgnored var changed: () -> Void = {}
    @ObservationIgnored var step: (Bool) -> Void = { _ in }

    var showsBar: Bool { clickThrough ? pointerInside : hovering || isKey || resizing }

    func setOpacity(_ value: Double) {
        opacity = PinOpacity.clamped(value)
        changed()
    }

    func toggleClickThrough() {
        clickThrough.toggle()
        changed()
    }
}

private final class PinPanel: FloatingPanelWindow {
    let state = PinState()
    var onClose: (() -> Void)?
    private let resize: PinResize
    private var monitors: [Any] = []

    override var canBecomeKey: Bool { true }

    init(frame: CGRect, image: CGSize) {
        resize = PinResize(image: image, opening: frame.size)
        super.init(contentRect: frame)
        level = .floating
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        state.close = { [weak self] in self?.close() }
        state.changed = { [weak self] in self?.stateChanged() }
        state.step = { [weak self] larger in self?.stepSize(larger: larger) }
    }

    private var visibleFrame: CGRect { (screen ?? NSScreen.screens[0]).visibleFrame }

    func resize(from start: CGRect, dragging handle: RegionHandle, by delta: CGVector) {
        place(resize.frame(start, dragging: handle, by: delta, in: visibleFrame))
    }

    private func stepSize(larger: Bool) {
        scale(by: larger ? PinResize.step : 1 / PinResize.step, around: CGPoint(x: frame.midX, y: frame.midY))
    }

    private func scale(by factor: CGFloat, around point: CGPoint) {
        place(resize.frame(frame, scaledBy: factor, around: point, in: visibleFrame))
    }

    private func place(_ frame: CGRect) {
        setFrame(backingAlignedRect(frame, options: .alignAllEdgesNearest), display: true)
    }

    override func magnify(with event: NSEvent) {
        scale(by: 1 + event.magnification, around: NSEvent.mouseLocation)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.modifierFlags.intersection([.command, .option, .control]) == .command else {
            return super.performKeyEquivalent(with: event)
        }
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "w", "q": close()
        case "+", "=": stepSize(larger: true)
        case "-": stepSize(larger: false)
        case "0": place(resize.openingSize(frame, in: visibleFrame))
        default: return super.performKeyEquivalent(with: event)
        }
        return true
    }

    override func becomeKey() {
        super.becomeKey()
        state.isKey = true
    }

    override func resignKey() {
        super.resignKey()
        state.isKey = false
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown, !isKeyWindow {
            makeKey()
        }
        super.sendEvent(event)
    }

    override func cancelOperation(_ sender: Any?) {
        close()
    }

    override func keyDown(with event: NSEvent) {
        switch event.key {
        case .upArrow: state.setOpacity(PinOpacity.stepped(state.opacity, up: true))
        case .downArrow: state.setOpacity(PinOpacity.stepped(state.opacity, up: false))
        default: super.keyDown(with: event)
        }
    }

    override func close() {
        stopWatchingPointer()
        super.close()
        onClose?()
        onClose = nil
    }

    private func stateChanged() {
        refreshShadow()
        if state.clickThrough {
            watchPointer()
        } else {
            stopWatchingPointer()
            ignoresMouseEvents = false
        }
    }

    private func watchPointer() {
        updatePointer()
        guard monitors.isEmpty else {
            return
        }
        if let global = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged], handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.updatePointer() }
        }) {
            monitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged], handler: { [weak self] event in
            MainActor.assumeIsolated { self?.updatePointer() }
            return event
        }) {
            monitors.append(local)
        }
    }

    private func stopWatchingPointer() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        state.pointerInside = false
    }

    private func updatePointer() {
        let pointer = NSEvent.mouseLocation
        let inside = frame.contains(pointer)
        if state.pointerInside != inside {
            withAnimation(Motion.reduced ? nil : Motion.fade) {
                state.pointerInside = inside
            }
        }
        guard NSEvent.pressedMouseButtons == 0 else {
            return
        }
        let inBar = inside && PinLayout.barStrip(in: frame, barHeight: state.barHeight).contains(pointer)
        if ignoresMouseEvents == inBar {
            ignoresMouseEvents = !inBar
        }
    }
}

private struct PinView: View {
    let image: NSImage
    let name: String
    let frameless: Bool
    let state: PinState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .top) {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .opacity(state.opacity)
                .accessibilityLabel(Text("Pinned \(name)"))
                .accessibilityValue(Text("\(PinOpacity.percent(state.opacity)) percent opacity"))
                .accessibilityAdjustableAction { direction in
                    state.setOpacity(PinOpacity.stepped(state.opacity, up: direction == .increment))
                }
                .accessibilityAction(named: Text("Close")) { state.close() }
                .accessibilityAction(named: state.clickThrough ? Text("Stop Clicking Through") : Text("Click Through")) {
                    state.toggleClickThrough()
                }
                .accessibilityAction(named: Text("Make larger")) { state.step(true) }
                .accessibilityAction(named: Text("Make smaller")) { state.step(false) }
            PinSurface(state: state, resizes: true)
            if let handle = state.grabbable, !state.clickThrough {
                PinEdgeHighlight(handle: handle, cornerRadius: frameless ? 0 : Theme.Radius.group)
                    .id(handle)
                    .transition(.opacity)
            }
            if state.showsBar {
                PinBar(state: state)
                    .padding(PinLayout.barInset)
                    .transition(.opacity)
            }
        }
        .modifier(PinFrame(frameless: frameless))
        .onHover { inside in
            withAnimation(reduceMotion ? nil : Motion.fade) {
                state.hovering = inside
            }
        }
        .animation(reduceMotion ? nil : Motion.fade, value: state.isKey)
        .animation(reduceMotion ? nil : Motion.fade, value: state.grabbable)
    }
}

private struct PinEdgeHighlight: View {
    let handle: RegionHandle
    let cornerRadius: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .circular)
        Color.clear
            .inkBorder(shape, width: 5, color: Theme.line)
            .inkBorder(shape.inset(by: 1.5), width: 2, color: .white)
            .mask {
                GeometryReader { proxy in
                    let zone = PinResize.zone(of: handle, in: proxy.size)
                    Rectangle()
                        .frame(width: zone.width, height: zone.height)
                        .position(x: zone.midX, y: proxy.size.height - zone.midY)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct PinBar: View {
    let state: PinState

    private static let track = LinearGradient(
        colors: [Color(hex: 0x6E6E76).opacity(0), Color(hex: 0x6E6E76)], startPoint: .leading, endPoint: .trailing
    )

    var body: some View {
        ViewThatFits {
            row { opacity(width: 120, percent: true) }
            row { opacity(width: 72, percent: true) }
            VStack(spacing: 2) {
                row {}
                opacity(width: 72, percent: false).padding(.bottom, 4)
            }
            row {}
        }
        .padding(3)
        .background { PinSurface(state: state, resizes: false) }
        .floatingPanel(RoundedRectangle(cornerRadius: Theme.Radius.group, style: .circular), opacity: FloatingPanel.Opacity.pinBar)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { state.barHeight = $0 }
    }

    private func row(@ViewBuilder middle: () -> some View) -> some View {
        HStack(spacing: 4) {
            Button { state.close() } label: {
                Image(systemName: "xmark").font(.system(size: 10, weight: .bold))
            }
            .buttonStyle(ThemeButtonStyle(.toolbar, floating: true))
            .themeTip("Close")
            .accessibilityLabel(Text("Close"))
            Spacer(minLength: 0)
            middle()
            Button { state.toggleClickThrough() } label: {
                Image(systemName: "cursorarrow").font(.system(size: 12, weight: .semibold))
            }
            .buttonStyle(ThemeButtonStyle(.toolbar, isOn: state.clickThrough, floating: true))
            .themeTip(clickThroughTip)
            .accessibilityLabel(Text("Click Through"))
        }
    }

    private func opacity(width: CGFloat, percent: Bool) -> some View {
        HStack(spacing: 6) {
            ThemeSlider(
                value: Binding(get: { state.opacity }, set: { state.setOpacity($0) }),
                range: PinOpacity.range,
                track: Self.track,
                checkerboard: true,
                width: width,
                floating: true,
                defaultValue: PinOpacity.full,
                accessibilityValue: { Self.label($0) }
            )
            .themeTip("Opacity", key: "↑ ↓")
            .accessibilityLabel(Text("Opacity"))
            if percent {
                Text(verbatim: Self.label(PinOpacity.full))
                    .hidden()
                    .overlay(alignment: .trailing) {
                        Text(verbatim: Self.label(state.opacity))
                    }
                    .font(.scaled(10.5, tabular: true))
                    .foregroundStyle(FloatingPanel.secondaryText)
                    .lineLimit(1)
                    .fixedSize()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 4)
    }

    private static func label(_ opacity: Double) -> String {
        (Double(PinOpacity.percent(opacity)) / 100).formatted(.percent.precision(.fractionLength(0)))
    }

    private var clickThroughTip: LocalizedStringResource {
        state.clickThrough ? "Stop Clicking Through" : "Click Through"
    }
}

private struct PinFrame: ViewModifier {
    let frameless: Bool
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        if frameless {
            content
        } else {
            let shape = RoundedRectangle(cornerRadius: Theme.Radius.group, style: .circular)
            content
                .clipShape(shape)
                .inkBorder(shape, width: 1, color: Color(hex: 0x16161A).opacity(contrast == .increased ? 0.6 : 0.18))
        }
    }
}

private struct PinSurface: NSViewRepresentable {
    let state: PinState
    let resizes: Bool

    func makeNSView(context: Context) -> NSView { SurfaceView(state: state, resizes: resizes) }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class SurfaceView: NSView {
        private let state: PinState
        private let resizes: Bool
        private var drag: (handle: RegionHandle, pointer: CGPoint, frame: CGRect)?

        init(state: PinState, resizes: Bool) {
            self.state = state
            self.resizes = resizes
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) is not supported")
        }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            guard let window else {
                return
            }
            if let handle = handle(under: event) {
                drag = (handle, NSEvent.mouseLocation, window.frame)
                state.resizing = true
                state.grabbable = handle
                return
            }
            NSCursor.closedHand.set()
            window.performDrag(with: event)
            window.invalidateCursorRects(for: self)
        }

        override func mouseDragged(with event: NSEvent) {
            guard let drag, let panel = window as? PinPanel else {
                return
            }
            let pointer = NSEvent.mouseLocation
            let delta = CGVector(dx: pointer.x - drag.pointer.x, dy: pointer.y - drag.pointer.y)
            panel.resize(from: drag.frame, dragging: drag.handle, by: delta)
        }

        override func mouseUp(with event: NSEvent) {
            drag = nil
            state.resizing = false
            state.grabbable = handle(under: event)
        }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            guard resizes, trackingAreas.isEmpty else {
                return
            }
            addTrackingArea(NSTrackingArea(rect: .zero, options: [.activeAlways, .mouseMoved, .mouseEnteredAndExited, .inVisibleRect], owner: self))
        }

        override func mouseEntered(with event: NSEvent) {
            highlight(handle(under: event))
        }

        override func mouseMoved(with event: NSEvent) {
            highlight(handle(under: event))
        }

        override func mouseExited(with event: NSEvent) {
            highlight(nil)
        }

        private func highlight(_ handle: RegionHandle?) {
            if drag == nil, state.grabbable != handle {
                state.grabbable = handle
            }
        }

        private func handle(under event: NSEvent) -> RegionHandle? {
            let point = convert(event.locationInWindow, from: nil)
            guard resizes, !state.clickThrough, bounds.contains(point), let content = window?.contentView,
                  content.hitTest(content.superview?.convert(event.locationInWindow, from: nil) ?? event.locationInWindow) === self else {
                return nil
            }
            let handle = PinResize.handle(at: point, in: bounds.size)
            return handle == .move ? nil : handle
        }

        override func resetCursorRects() {
            guard resizes else {
                addCursorRect(bounds, cursor: .openHand)
                return
            }
            let edge = PinResize.edge
            addCursorRect(bounds.insetBy(dx: edge, dy: edge), cursor: .openHand)
            for handle in RegionHandle.allCases {
                guard let position = handle.resizePosition else {
                    continue
                }
                addCursorRect(PinResize.zone(of: handle, in: bounds.size), cursor: .frameResize(position: position, directions: .all))
            }
        }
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
