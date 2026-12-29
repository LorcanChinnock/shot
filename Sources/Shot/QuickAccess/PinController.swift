import AppKit
import ShotCore
import SwiftUI

@MainActor
final class PinController {
    static let shared = PinController()

    private var panels: [PinPanel] = []

    func pin(_ url: URL, styled: Bool = false, from origin: CGRect? = nil, whenRead: (@MainActor () -> Void)? = nil) {
        Task { [weak self] in
            let loaded = await Task.detached { () -> (SendableImage, CGSize, CGFloat, Bool)? in
                guard let data = try? Data(contentsOf: url), let image = ImageCodec.image(from: data) else {
                    return nil
                }
                let size = CGSize(width: image.width, height: image.height)
                guard let shown = image.fitting(longestSide: CGImage.longestLayerSide) else {
                    return nil
                }
                return (SendableImage(shown), size, ImageCodec.scale(of: data), styled || image.hasTransparentPixels)
            }.value
            whenRead?()
            guard let self else {
                return
            }
            guard let (image, pixels, scale, frameless) = loaded else {
                Toast.error("Couldn't read \(url.lastPathComponent)")
                return
            }
            self.show(image.image, pixels: pixels, scale: scale, name: url.lastPathComponent, frameless: frameless, from: origin)
        }
    }

    private func show(_ image: CGImage, pixels: CGSize, scale: CGFloat, name: String, frameless: Bool, from origin: CGRect?) {
        let size = CGSize(width: pixels.width / max(scale, 1), height: pixels.height / max(scale, 1))
        let screen = NSScreen.underPointer ?? NSScreen.screens[0]
        let frame = PinLayout.initialFrame(for: size, in: screen.visibleFrame, index: panels.count)
        let panel = PinPanel(frame: frame, image: image, size: size, backdrop: frameless ? nil : NSColor(Theme.window))
        panel.hasShadow = !frameless
        panel.contentView = NSView(hosting: PinView(picture: panel.picture, name: name, frameless: frameless, state: panel.state))
        panel.onClose = { [weak self] in
            Task { @MainActor in
                self?.panels.removeAll { !$0.isVisible }
            }
        }
        panels.append(panel)
        guard let origin else {
            panel.orderFrontRegardless()
            panel.makeKey()
            return
        }
        let reduced = Motion.reduced
        if !reduced {
            panel.setFrame(PinLayout.launchFrame(for: frame, from: origin), display: false)
        }
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        panel.makeKey()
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
    var usingKeyboard = false
    var resizing = false

    @ObservationIgnored var close: () -> Void = {}
    @ObservationIgnored var changed: () -> Void = {}
    @ObservationIgnored var barResized: () -> Void = {}
    @ObservationIgnored var step: (Bool) -> Void = { _ in }
    @ObservationIgnored var barSize = CGSize.zero {
        didSet {
            if barSize != oldValue {
                barResized()
            }
        }
    }

    var showsBar: Bool { usingKeyboard || (clickThrough ? pointerInside : hovering || resizing) }

    func setOpacity(_ value: Double) {
        opacity = PinOpacity.clamped(value)
        changed()
    }

    func toggleClickThrough() {
        setClickThrough(!clickThrough)
    }

    func setClickThrough(_ on: Bool) {
        if clickThrough != on {
            clickThrough = on
            changed()
        }
    }
}

private final class PinPanel: FloatingPanelWindow {
    let state = PinState()
    var onClose: (() -> Void)?
    let picture: PinPictureView
    private let resize: PinResize
    private var monitors: [Any] = []
    private var clickMonitors: [Any] = []

    private static var interrupted: NSRunningApplication?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func makeKey() {
        let front = NSWorkspace.shared.frontmostApplication
        if front != .current {
            Self.interrupted = front
            makeMain()
            NSApp.activate()
        } else if !(NSApp.mainWindow is PinPanel) {
            Self.interrupted = nil
        }
        super.makeKey()
    }

    init(frame: CGRect, image: CGImage, size: CGSize, backdrop: NSColor?) {
        resize = PinResize(image: size, opening: frame.size)
        picture = PinPictureView(image: image, size: size, opening: frame.size, backdrop: backdrop)
        super.init(contentRect: frame)
        level = .floating
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        watchPicture()
        clickMonitors = Self.monitors(for: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] event in
            if let self, event.window !== self {
                state.usingKeyboard = false
                state.setClickThrough(true)
            }
        }
        state.close = { [weak self] in self?.close() }
        state.changed = { [weak self] in self?.stateChanged() }
        state.barResized = { [weak self] in
            if let self, state.clickThrough {
                updatePointer()
            }
        }
        state.step = { [weak self] larger in
            guard let self, let placement = picture.placement else {
                return
            }
            place(resize.scaled(placement, by: larger ? PinResize.step : 1 / PinResize.step, in: visibleFrame))
        }
    }

    private func watchPicture() {
        picture.onResize = { [weak self] start, handle, delta, scalingPicture in
            guard let self else {
                return
            }
            let wholePoints = CGVector(dx: delta.dx.rounded(), dy: delta.dy.rounded())
            place(resize.dragged(start, by: wholePoints, handle: handle, scalingPicture: scalingPicture, in: visibleFrame))
        }
        picture.onResizing = { [weak self] in self?.state.resizing = $0 }
    }

    private var visibleFrame: CGRect { (screen ?? NSScreen.screens[0]).visibleFrame }

    private func place(_ placement: PinPlacement) {
        picture.show(placement) {
            setFrame(backingAlignedRect(placement.frame, options: .alignAllEdgesNearest), display: true)
        }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.modifierFlags.intersection([.command, .option, .control]) == .command else {
            return super.performKeyEquivalent(with: event)
        }
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "w", "q": close()
        case "+", "=": picture.zoomIn()
        case "-": picture.zoomOut()
        case "1": picture.zoomToActualSize()
        case "0": reset()
        default: return super.performKeyEquivalent(with: event)
        }
        return true
    }

    private func reset() {
        if let placement = picture.placement {
            place(resize.reset(placement, in: visibleFrame))
        }
    }

    override func resignKey() {
        super.resignKey()
        state.usingKeyboard = false
        picture.spaceHeld = false
    }

    override func sendEvent(_ event: NSEvent) {
        if state.clickThrough, [.scrollWheel, .magnify, .smartMagnify].contains(event.type) {
            return
        }
        if event.type == .leftMouseDown {
            state.usingKeyboard = false
            if !isKeyWindow {
                makeKey()
            }
        }
        if event.type == .keyDown, event.key != .space, !state.usingKeyboard {
            state.usingKeyboard = true
            contentView?.layoutSubtreeIfNeeded()
        }
        super.sendEvent(event)
    }

    override func cancelOperation(_ sender: Any?) {
        close()
    }

    override func keyDown(with event: NSEvent) {
        switch event.key {
        case .space: picture.spaceHeld = true
        case .upArrow: state.setOpacity(PinOpacity.stepped(state.opacity, up: true))
        case .downArrow: state.setOpacity(PinOpacity.stepped(state.opacity, up: false))
        default: super.keyDown(with: event)
        }
    }

    override func keyUp(with event: NSEvent) {
        if event.key == .space {
            picture.spaceHeld = false
        } else {
            super.keyUp(with: event)
        }
    }

    override func close() {
        stopWatchingPointer()
        clickMonitors.forEach(NSEvent.removeMonitor)
        clickMonitors = []
        if isKeyWindow, let returning = Self.interrupted {
            NSApp.yieldActivation(to: returning)
            returning.activate()
        }
        super.close()
        onClose?()
        onClose = nil
    }

    private func stateChanged() {
        refreshShadow()
        if state.clickThrough {
            watchPointer()
        } else {
            if !monitors.isEmpty {
                state.hovering = state.pointerInside
            }
            stopWatchingPointer()
            ignoresMouseEvents = false
        }
    }

    private func watchPointer() {
        updatePointer()
        guard monitors.isEmpty else {
            return
        }
        monitors = Self.monitors(for: [.mouseMoved, .leftMouseDragged, .leftMouseUp, .rightMouseUp, .otherMouseUp]) { [weak self] _ in self?.updatePointer() }
    }

    private static func monitors(for events: NSEvent.EventTypeMask, handler: @escaping @MainActor (NSEvent) -> Void) -> [Any] {
        let global = NSEvent.addGlobalMonitorForEvents(matching: events) { event in
            MainActor.assumeIsolated { handler(event) }
        }
        let local = NSEvent.addLocalMonitorForEvents(matching: events) { event in
            MainActor.assumeIsolated { handler(event) }
            return event
        }
        return [global, local].compactMap { $0 }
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
                if !inside {
                    state.usingKeyboard = false
                }
            }
        }
        guard NSEvent.pressedMouseButtons == 0 else {
            return
        }
        let inBar = PinLayout.barFrame(in: frame, bar: state.barSize).contains(pointer)
        if ignoresMouseEvents == inBar {
            ignoresMouseEvents = !inBar
        }
    }
}

private struct PinView: View {
    let picture: PinPictureView
    let name: String
    let frameless: Bool
    let state: PinState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topLeading) {
            PinPicture(view: picture, resizes: !state.clickThrough)
                .opacity(state.opacity)
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isImage)
                .accessibilityLabel(Text("Pinned \(name)"))
                .accessibilityValue(Text("\(PinOpacity.percent(state.opacity)) percent opacity"))
                .accessibilityAdjustableAction { direction in
                    state.setOpacity(PinOpacity.stepped(state.opacity, up: direction == .increment))
                }
                .accessibilityAction(named: Text("Close")) { state.close() }
                .accessibilityAction(named: state.clickThrough ? Text("Use Pin") : Text("Click Through")) {
                    state.toggleClickThrough()
                }
                .accessibilityAction(named: Text("Make larger")) { state.step(true) }
                .accessibilityAction(named: Text("Make smaller")) { state.step(false) }
            if state.showsBar {
                PinBar(state: state, picture: picture)
                    .padding(PinLayout.barInset)
                    .transition(.opacity)
            }
        }
        .modifier(PinFrame(frameless: frameless))
        .onHover { inside in
            withAnimation(reduceMotion ? nil : Motion.fade) {
                state.hovering = inside
                if !inside {
                    state.usingKeyboard = false
                }
            }
        }
        .animation(reduceMotion ? nil : Motion.fade, value: state.usingKeyboard)
    }
}

private struct PinBar: View {
    let state: PinState
    let picture: PinPictureView

    private static let track = LinearGradient(
        colors: [Color(hex: 0x6E6E76).opacity(0), Color(hex: 0x6E6E76)], startPoint: .leading, endPoint: .trailing
    )

    var body: some View {
        Group {
            if state.clickThrough {
                ViewThatFits {
                    row { useButton(titled: true) }
                    row { useButton(titled: false).themeTip("Use Pin") }
                }
            } else {
                ViewThatFits {
                    row {
                        opacity(width: 96, percent: true)
                        clickThroughButton
                    }
                    VStack(spacing: 2) {
                        row { clickThroughButton }
                        opacity(width: 72, percent: false).padding(.bottom, 4)
                    }
                    row { clickThroughButton }
                }
            }
        }
        .padding(3)
        .background { surface }
        .floatingPanel(RoundedRectangle(cornerRadius: Theme.Radius.group, style: .circular), opacity: FloatingPanel.Opacity.pinBar)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { state.barSize = $0 }
    }

    private var surface: some View {
        PinBarSurface(picture: picture) { state.setClickThrough(false) }
    }

    private func row(@ViewBuilder controls: () -> some View) -> some View {
        HStack(spacing: 4) {
            Button { state.close() } label: {
                Image(systemName: "xmark").font(.system(size: 10, weight: .bold))
            }
            .buttonStyle(ThemeButtonStyle(.toolbar, floating: true))
            .themeTip("Close")
            .accessibilityLabel(Text("Close"))
            controls()
        }
    }

    private var pointerIcon: some View {
        Image(systemName: "cursorarrow").font(.system(size: 12, weight: .semibold))
    }

    private var clickThroughButton: some View {
        Button { state.setClickThrough(true) } label: { pointerIcon }
            .buttonStyle(ThemeButtonStyle(.toolbar, floating: true))
            .themeTip("Click Through")
            .accessibilityLabel(Text("Click Through"))
    }

    private func useButton(titled: Bool) -> some View {
        Button { state.setClickThrough(false) } label: {
            HStack(spacing: 6) {
                pointerIcon
                if titled {
                    Text("Use Pin").fixedSize()
                }
            }
        }
        .buttonStyle(ThemeButtonStyle(.secondary, floating: true))
        .accessibilityLabel(Text("Use Pin"))
        .overlay { surface.accessibilityHidden(true) }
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
