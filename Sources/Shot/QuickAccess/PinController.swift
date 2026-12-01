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
        let panel = PinPanel(frame: frame, aspect: size)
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
    var barHeight: CGFloat = 0

    @ObservationIgnored var close: () -> Void = {}
    @ObservationIgnored var changed: () -> Void = {}

    var showsBar: Bool { clickThrough ? pointerInside : hovering || isKey }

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
    private var monitors: [Any] = []

    override var canBecomeKey: Bool { true }

    init(frame: CGRect, aspect: CGSize) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel, .resizable])
        level = .floating
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        contentAspectRatio = aspect
        let shorter = min(aspect.width, aspect.height)
        if shorter > 0 {
            contentMinSize = CGSize(width: aspect.width * 48 / shorter, height: aspect.height * 48 / shorter)
        }
        state.close = { [weak self] in self?.close() }
        state.changed = { [weak self] in self?.stateChanged() }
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
            WindowDragArea()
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

private struct PinBar: View {
    let state: PinState

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(label: true, slider: true)
            row(label: false, slider: true)
            row(label: false, slider: false)
        }
        .padding(3)
        .floatingPanel(RoundedRectangle(cornerRadius: Theme.Radius.group, style: .circular), opacity: FloatingPanel.Opacity.pinBar)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { state.barHeight = $0 }
    }

    private func row(label: Bool, slider: Bool) -> some View {
        HStack(spacing: 4) {
            Button { state.close() } label: {
                Image(systemName: "xmark").font(.system(size: 10, weight: .bold))
            }
            .buttonStyle(ThemeButtonStyle(.toolbar, floating: true))
            .themeTip("Close")
            .accessibilityLabel(Text("Close"))
            if label {
                Text("Pinned · \(PinOpacity.percent(PinOpacity.full))%")
                    .hidden()
                    .overlay(alignment: .leading) {
                        Text("Pinned · \(PinOpacity.percent(state.opacity))%")
                    }
                    .font(.scaled(10.5, tabular: true))
                    .foregroundStyle(FloatingPanel.secondaryText)
                    .lineLimit(1)
                    .fixedSize()
                    .accessibilityHidden(true)
            }
            Spacer(minLength: 0)
            if slider {
                ThemeSlider(
                    value: Binding(get: { state.opacity }, set: { state.setOpacity($0) }),
                    range: PinOpacity.range,
                    width: 60,
                    floating: true,
                    defaultValue: PinOpacity.full
                )
                .accessibilityLabel(Text("Opacity"))
                .padding(.horizontal, 4)
            }
            Button { state.toggleClickThrough() } label: {
                Image(systemName: "cursorarrow").font(.system(size: 12, weight: .semibold))
            }
            .buttonStyle(ThemeButtonStyle(.toolbar, isOn: state.clickThrough, floating: true))
            .themeTip(clickThroughTip)
            .accessibilityLabel(Text("Click Through"))
        }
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

private struct WindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class DragView: NSView {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            window?.performDrag(with: event)
        }
    }
}
