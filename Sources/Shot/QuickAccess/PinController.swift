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
    var picture = PinPlacement.whole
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
        state.step = { [weak self] larger in
            guard let self else {
                return
            }
            place(resize.scaled(placement, by: larger ? PinResize.step : 1 / PinResize.step, in: visibleFrame))
        }
    }

    private var visibleFrame: CGRect { (screen ?? NSScreen.screens[0]).visibleFrame }

    var placement: PinPlacement { PinPlacement(frame: frame, picture: state.picture) }

    func drag(_ start: PinPlacement, from handle: RegionHandle, by delta: CGVector) {
        place(resize.dragged(start, by: delta, handle: handle, in: visibleFrame))
    }

    func zoom(by factor: CGFloat, around point: CGPoint) {
        place(resize.zoomed(placement, by: factor, around: point))
    }

    func pan(by delta: CGVector) {
        place(resize.panned(placement, by: delta))
    }

    private func place(_ placement: PinPlacement) {
        state.picture = placement.picture
        if placement.frame != frame {
            setFrame(backingAlignedRect(placement.frame, options: .alignAllEdgesNearest), display: true)
        }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.modifierFlags.intersection([.command, .option, .control]) == .command else {
            return super.performKeyEquivalent(with: event)
        }
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "w", "q": close()
        case "+", "=": zoom(by: PinResize.step, around: CGPoint(x: frame.midX, y: frame.midY))
        case "-": zoom(by: 1 / PinResize.step, around: CGPoint(x: frame.midX, y: frame.midY))
        case "0": place(resize.reset(placement, in: visibleFrame))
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
            PinPicture(image: image, picture: state.picture)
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
            PinSurface(state: state, resizes: !state.clickThrough)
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
    }
}

private struct PinPicture: View {
    let image: NSImage
    let picture: CGRect

    var body: some View {
        GeometryReader { proxy in
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .frame(width: proxy.size.width * picture.width, height: proxy.size.height * picture.height)
                .offset(x: proxy.size.width * picture.minX, y: proxy.size.height * (1 - picture.maxY))
        }
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isImage)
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

    func makeNSView(context: Context) -> SurfaceView { SurfaceView(state: state, resizes: resizes) }

    func updateNSView(_ view: SurfaceView, context: Context) {
        view.resizes = resizes
    }

    final class SurfaceView: NSView {
        private let state: PinState
        private var drag: (handle: RegionHandle, pointer: CGPoint, start: PinPlacement)?
        var resizes: Bool {
            didSet {
                if resizes != oldValue {
                    window?.invalidateCursorRects(for: self)
                }
            }
        }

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
            guard let panel = window as? PinPanel else {
                return
            }
            let handle = resizes ? PinResize.handle(at: convert(event.locationInWindow, from: nil), in: bounds.size) : .move
            if handle != .move {
                drag = (handle, NSEvent.mouseLocation, panel.placement)
                state.resizing = true
                return
            }
            NSCursor.closedHand.set()
            panel.performDrag(with: event)
            panel.invalidateCursorRects(for: self)
        }

        override func mouseDragged(with event: NSEvent) {
            guard let drag, let panel = window as? PinPanel else {
                return
            }
            let pointer = NSEvent.mouseLocation
            let delta = CGVector(dx: pointer.x - drag.pointer.x, dy: pointer.y - drag.pointer.y)
            panel.drag(drag.start, from: drag.handle, by: delta)
        }

        override func mouseUp(with event: NSEvent) {
            drag = nil
            state.resizing = false
        }

        override func magnify(with event: NSEvent) {
            (window as? PinPanel)?.zoom(by: 1 + event.magnification, around: NSEvent.mouseLocation)
        }

        override func scrollWheel(with event: NSEvent) {
            guard let panel = window as? PinPanel else {
                return
            }
            if event.modifierFlags.contains(.command) || event.modifierFlags.contains(.control) {
                panel.zoom(by: exp(event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 0.01 : 0.1)), around: NSEvent.mouseLocation)
                return
            }
            let step: CGFloat = event.hasPreciseScrollingDeltas ? 1 : 10
            if event.modifierFlags.contains(.shift), event.scrollingDeltaX == 0 {
                panel.pan(by: CGVector(dx: event.scrollingDeltaY * step, dy: 0))
                return
            }
            panel.pan(by: CGVector(dx: event.scrollingDeltaX * step, dy: -event.scrollingDeltaY * step))
        }

        override func resetCursorRects() {
            guard resizes else {
                addCursorRect(bounds, cursor: .openHand)
                return
            }
            addCursorRect(bounds.insetBy(dx: PinResize.edge, dy: PinResize.edge), cursor: .openHand)
            for handle in RegionHandle.allCases {
                if let position = handle.resizePosition {
                    addCursorRect(PinResize.zone(of: handle, in: bounds.size), cursor: .frameResize(position: position, directions: .all))
                }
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
        case .right: .right
        case .bottom: .bottom
        case .left: .left
        case .topRight: .topRight
        case .bottomRight: .bottomRight
        case .bottomLeft: .bottomLeft
        }
    }
}
