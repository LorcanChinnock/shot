import AppKit
import AVFoundation
import Observation
import os
import ShotCore
import SwiftUI

private let log = Logger.shot("recording")

@MainActor
@Observable
final class RecordingSetupModel {
    var mode: CaptureTarget
    var pixelSize: CGSize = .zero
    var cameraOn: Bool
    var microphoneOn: Bool
    var devices: RecordingDevices {
        get { RecordingDevices(microphone: microphoneOn, camera: cameraOn) }
        set {
            microphoneOn = newValue.microphone
            cameraOn = newValue.camera
        }
    }
    var cursorOn: Bool
    var systemAudioOn: Bool
    var fps: Int
    var frameRates: [Int] = RecordingFrameRate.all
    var microphoneName: String {
        CaptureDevices.device(id: microphoneID, for: .audio)?.localizedName ?? String(localized: "Microphone")
    }
    var microphoneID: String {
        SettingsStore.shared.value(forKey: PreferenceKey.microphoneDeviceID) as? String ?? ""
    }
    var frameLabel = ""
    var windowID: CGWindowID?
    var pageInsets: PageInsets?
    var countdown: Int? {
        didSet { onCountdown(countdown) }
    }
    var countdownSeconds: Int
    @ObservationIgnored private let onCountdown: (Int?) -> Void

    init(mode: CaptureTarget, prefs: Preferences, devices: RecordingDevices, countdownSeconds: Int, onCountdown: @escaping (Int?) -> Void) {
        self.mode = mode
        self.countdownSeconds = countdownSeconds
        self.onCountdown = onCountdown
        cameraOn = devices.camera
        microphoneOn = devices.microphone
        cursorOn = prefs.recordShowsCursor
        systemAudioOn = prefs.recordSystemAudio
        fps = prefs.recordingFPS
    }

    func fitFrameRate(to screen: NSScreen) {
        let display = screen.maximumFramesPerSecond
        frameRates = RecordingFrameRate.offered(maximumDisplayRate: display)
        fps = RecordingFrameRate.effective(setting: fps, displayRate: display)
    }

    var options: Recorder.Options {
        .init(camera: cameraOn, microphone: microphoneOn, showsCursor: cursorOn, systemAudio: systemAudioOn, fps: fps, windowID: windowID, pageInsets: pageInsets)
    }
}

@MainActor
final class RecordingSetupController {
    enum Result: @unchecked Sendable {
        case start(screen: NSScreen, region: CGRect, options: Recorder.Options)
        case cancel
    }

    private let model: RecordingSetupModel
    private var screen: NSScreen
    private var region: CGRect
    private var ratio: CGFloat?
    private var frame: SetupFramePanel?
    private var handles: [RegionHandle: HandlePanel] = [:]
    private var bar: SetupBarPanel?
    private var countdownPanel: CountdownPanel?
    private var countdownTask: Task<Void, Never>?
    private var continuation: CheckedContinuation<Result, Never>?
    private let showsSetup: Bool
    private var preparing = false

    init(mode: CaptureTarget, screen: NSScreen, region: CGRect, windowID: CGWindowID?, pageInsets: PageInsets?, ratio: CGFloat?, devices: RecordingDevices?, start: RecordingStart, onCountdown: @escaping (Int?) -> Void) {
        model = RecordingSetupModel(mode: mode, prefs: Preferences(), devices: devices ?? RecordingDevices(prefs: Preferences()), countdownSeconds: start.countdown, onCountdown: onCountdown)
        showsSetup = start.showsSetup
        self.screen = screen
        self.region = region
        self.ratio = ratio
        model.windowID = windowID
        model.pageInsets = pageInsets
        model.fitFrameRate(to: screen)
    }

    struct Pick {
        let screen: NSScreen
        let region: CGRect
        let windowID: CGWindowID?
        var pageInsets: PageInsets?
        let ratio: CGFloat?
        var optionHeld = false
        var delay = 0
        var target = CaptureTarget.area
        var devices: RecordingDevices?
    }

    enum PickOutcome {
        case picked(Pick)
        case switchKind(CaptureTarget)
        case cancelled
    }

    static func pickRegion(
        mode: CaptureTarget, offersDelay: Bool = true, remembering: Bool = false, opensOverlayOnScreen: Bool = false, offersKindSwitch: Bool = false,
        devices: RecordingDevices? = nil
    ) async -> PickOutcome {
        let screens = NSScreen.screens
        if mode == .screen, !opensOverlayOnScreen {
            let screen = NSScreen.underPointer ?? screens[0]
            return .picked(Pick(screen: screen, region: screen.fullCaptureFrame, windowID: nil, ratio: nil, target: .screen))
        }
        let displays = screens.map { OverlayDisplay(frame: $0.frame, scale: $0.backingScaleFactor, image: nil) }
        let windows = WindowCapturer.onScreenWindows()
        let result = await SelectionOverlayController.select(
            displays: displays, target: mode, offersDelay: offersDelay, recording: true, offersKindSwitch: offersKindSwitch, devices: devices, windows: windows, isLive: true
        )
        if remembering {
            Preferences().recordTarget = result.target
        }
        if result.switchesKind {
            return .switchKind(result.target)
        }
        guard let selection = result.selection else {
            return .cancelled
        }
        let optionHeld = result.modifiers.contains(.option)
        switch selection {
        case let .area(index, rect, ratio):
            let screen = screens[index]
            return .picked(Pick(screen: screen, region: rect.offsetBy(dx: screen.frame.minX, dy: screen.frame.minY), windowID: nil, ratio: ratio, optionHeld: optionHeld, delay: result.delay, target: .area, devices: result.devices))
        case let .window(info):
            let (screen, region) = region(of: info)
            return .picked(Pick(screen: screen, region: region, windowID: info.windowID, ratio: nil, optionHeld: optionHeld, delay: result.delay, target: .window, devices: result.devices))
        case let .page(info, insets):
            let (screen, region) = region(of: info, insets: insets)
            return .picked(Pick(screen: screen, region: region, windowID: info.windowID, pageInsets: insets, ratio: nil, optionHeld: optionHeld, delay: result.delay, target: .window, devices: result.devices))
        case let .fullDisplay(index):
            return .picked(Pick(screen: screens[index], region: screens[index].fullCaptureFrame, windowID: nil, ratio: nil, optionHeld: optionHeld, delay: result.delay, target: .screen, devices: result.devices))
        }
    }

    static func region(of window: WindowInfo, insets: PageInsets? = nil) -> (screen: NSScreen, region: CGRect) {
        let screens = NSScreen.screens
        let frame = Geometry.flip(insets?.page(in: window.frame) ?? window.frame, primaryHeight: screens.first?.frame.height ?? 0)
        let screen = screens.first { $0.frame.contains(CGPoint(x: frame.midX, y: frame.midY)) } ?? screens[0]
        return (screen, frame.intersection(screen.frame))
    }

    func run() async -> Result {
        await withCheckedContinuation { continuation in
            self.continuation = continuation
            Task {
                if showsSetup {
                    await showSetup(placeCamera: true)
                } else {
                    if model.cameraOn {
                        preparing = true
                        await showCamera()
                        preparing = false
                    }
                    confirm()
                }
            }
        }
    }

    func confirm() {
        guard model.countdown == nil, continuation != nil, !preparing else {
            return
        }
        setSetupVisible(false)
        guard model.countdownSeconds > 0 else {
            finish(.start(screen: screen, region: region, options: model.options))
            return
        }
        model.countdown = model.countdownSeconds
        let panel = CountdownPanel(kind: .recording, total: model.countdownSeconds, center: CGPoint(x: region.midX, y: region.midY), remaining: { [model] in model.countdown }) { [weak self] in
            self?.cancelCountdown()
        }
        panel.orderFrontRegardless()
        panel.makeKey()
        countdownPanel = panel
        countdownTask = Task {
            for remaining in stride(from: model.countdownSeconds, through: 1, by: -1) {
                model.countdown = remaining
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled {
                    return
                }
            }
            finish(.start(screen: screen, region: region, options: model.options))
        }
    }

    func cancel() {
        CameraBubble.shared.hide()
        finish(.cancel)
    }

    private func cancelCountdown() {
        guard showsSetup else {
            cancel()
            return
        }
        countdownTask?.cancel()
        countdownTask = nil
        countdownPanel?.orderOut(nil)
        countdownPanel = nil
        model.countdown = nil
        setSetupVisible(true)
    }

    private func finish(_ result: Result) {
        countdownTask?.cancel()
        countdownPanel?.orderOut(nil)
        countdownPanel = nil
        model.countdown = nil
        tearDownSetup()
        continuation?.resume(returning: result)
        continuation = nil
    }

    func switchMode(_ mode: CaptureTarget) async {
        guard model.countdown == nil else {
            return
        }
        setSetupVisible(false)
        if case let .picked(picked) = await Self.pickRegion(mode: mode, remembering: true, devices: model.devices) {
            model.mode = picked.target
            model.countdownSeconds = RecordingStart.after(adjustBeforeRecording: false, countdown: picked.delay, optionHeld: false).countdown
            screen = picked.screen
            model.fitFrameRate(to: picked.screen)
            region = picked.region
            model.windowID = picked.windowID
            model.pageInsets = picked.pageInsets
            if let devices = picked.devices {
                model.devices = devices
            }
            if !model.cameraOn {
                CameraBubble.shared.hide()
            }
            ratio = picked.ratio
            tearDownSetup()
            await showSetup(placeCamera: true)
        } else {
            setSetupVisible(true)
        }
    }

    func toggleCamera() async {
        model.cameraOn.toggle()
        if model.cameraOn {
            await showCamera()
        } else {
            CameraBubble.shared.hide()
        }
    }

    func toggleMicrophone() async {
        model.microphoneOn.toggle()
        await updateMicrophonePreview()
    }

    func toggleCursor() {
        model.cursorOn.toggle()
    }

    func toggleSystemAudio() {
        model.systemAudioOn.toggle()
    }

    func setFrameRate(_ fps: Int) {
        model.fps = fps
    }

    private func updateMicrophonePreview() async {
        let preview = DevicePreview.setupMicrophone
        guard model.microphoneOn, bar?.isVisible == true else {
            preview.stop()
            return
        }
        await preview.start(deviceID: Preferences().microphoneDeviceID)
        if AVCaptureDevice.authorizationStatus(for: .audio) != .authorized {
            model.microphoneOn = false
        }
    }

    private func showSetup(placeCamera: Bool) async {
        CameraBubble.shared.showsHandle = true
        let frame = SetupFramePanel(screen: screen.frame, visible: screen.visibleFrame)
        frame.orderFrontRegardless()
        self.frame = frame
        for handle in RegionHandle.allCases {
            let panel = HandlePanel(handle: handle) { [weak self] delta in
                self?.drag(handle, by: delta)
            }
            panel.place(at: handle.anchor(in: region), within: handle == .move ? screen.visibleFrame : screen.frame)
            panel.orderFrontRegardless()
            handles[handle] = panel
        }
        let bar = SetupBarPanel(model: model, actions: .init(
            switchMode: { [weak self] mode in Task { await self?.switchMode(mode) } },
            toggleCamera: { [weak self] in Task { await self?.toggleCamera() } },
            toggleMicrophone: { [weak self] in Task { await self?.toggleMicrophone() } },
            microphoneChanged: { [weak self] in Task { await self?.updateMicrophonePreview() } },
            toggleCursor: { [weak self] in self?.toggleCursor() },
            toggleSystemAudio: { [weak self] in self?.toggleSystemAudio() },
            setFrameRate: { [weak self] in self?.setFrameRate($0) },
            resizeCamera: { [weak self] step in
                if self?.model.cameraOn == true {
                    CameraBubble.shared.step(by: step)
                }
            },
            moveCamera: { [weak self] right, up in
                if self?.model.cameraOn == true {
                    CameraBubble.shared.nudge(right: right, up: up)
                }
            },
            record: { [weak self] in self?.confirm() },
            cancel: { [weak self] in self?.cancel() },
            stepFrame: { [weak self] right, up, resizing in self?.stepFrame(right: right, up: up, resizing: resizing) }
        ))
        bar.onResize = { [weak self] in self?.updateGeometry() }
        self.bar = bar
        updateGeometry()
        bar.orderFrontRegardless()
        bar.makeKey()
        Task { await updateMicrophonePreview() }
        if placeCamera, model.cameraOn {
            await showCamera()
        }
    }

    private func showCamera() async {
        if model.windowID != nil {
            model.cameraOn = false
            CameraBubble.shared.hide()
            return
        }
        if !(await CameraBubble.shared.showFromPreferences(in: region)) {
            model.cameraOn = false
        }
    }

    private func drag(_ handle: RegionHandle, by delta: CGVector) {
        let adjusted = handle.adjust(region, by: delta, in: screen.frame, ratio: ratio)
        if handle == .move {
            CameraBubble.shared.move(by: CGVector(dx: adjusted.minX - region.minX, dy: adjusted.minY - region.minY))
        }
        region = adjusted
        CameraBubble.shared.setRegion(region)
        model.mode = .area
        model.windowID = nil
        model.pageInsets = nil
        updateGeometry()
    }

    private func stepFrame(right: CGFloat, up: CGFloat, resizing: Bool) {
        drag(resizing ? .topRight : .move, by: CGVector(dx: right, dy: up))
        if !(NSApp.currentEvent?.isARepeat ?? false), let bar {
            NSAccessibility.post(element: bar, notification: .announcementRequested, userInfo: [.announcement: model.frameLabel, .priority: NSAccessibilityPriorityLevel.medium.rawValue])
        }
    }

    private func updateGeometry() {
        for (handle, panel) in handles {
            panel.place(at: handle.anchor(in: region), within: handle == .move ? screen.visibleFrame : screen.frame)
        }
        bar?.place(below: region, on: screen)
        model.pixelSize = CGSize(width: Geometry.evenFloor(region.width * screen.backingScaleFactor), height: Geometry.evenFloor(region.height * screen.backingScaleFactor))
        model.frameLabel = RecordSetupFrame.label(pixels: model.pixelSize, ratio: ratio)
        let avoiding = [handles[.move]?.frame, bar?.frame].compactMap(\.self)
        frame?.update(region: region, label: model.frameLabel, avoiding: avoiding)
    }

    private func setSetupVisible(_ visible: Bool) {
        CameraBubble.shared.showsHandle = visible
        for panel in [frame as NSWindow?, bar] + handles.values.map({ $0 as NSWindow? }) {
            if visible {
                panel?.orderFrontRegardless()
            } else {
                panel?.orderOut(nil)
            }
        }
        if visible {
            frame?.order(.below, relativeTo: 0)
            bar?.makeKey()
            Task { await updateMicrophonePreview() }
        } else {
            DevicePreview.setupMicrophone.stop()
        }
    }

    private func tearDownSetup() {
        setSetupVisible(false)
        frame = nil
        bar = nil
        handles.removeAll()
    }
}

private final class HandlePanel: NSPanel {
    private let handle: RegionHandle

    init(handle: RegionHandle, onDrag: @escaping (CGVector) -> Void) {
        self.handle = handle
        let size = handle == .move ? NSSize(width: 56, height: 24) : NSSize(width: 20, height: 20)
        super.init(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        contentView = HandleView(handle: handle, onDrag: onDrag)
    }

    func place(at anchor: CGPoint, within bounds: CGRect) {
        let size = frame.size
        var x = anchor.x - size.width / 2
        var y = handle == .move ? anchor.y + 14 : anchor.y - size.height / 2
        if handle == .move, y + size.height > bounds.maxY - 4 {
            y = anchor.y - size.height - 18
        }
        x = min(max(x, bounds.minX + 4), bounds.maxX - size.width - 4)
        y = min(max(y, bounds.minY + 4), bounds.maxY - size.height - 4)
        setFrameOrigin(CGPoint(x: x.rounded(), y: y.rounded()))
    }
}

private final class HandleView: NSView {
    private let handle: RegionHandle
    private let onDrag: (CGVector) -> Void
    private var last: CGPoint?
    private static let line = NSColor(Theme.line)

    init(handle: RegionHandle, onDrag: @escaping (CGVector) -> Void) {
        self.handle = handle
        self.onDrag = onDrag
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        last = NSEvent.mouseLocation
        if handle == .move {
            NSCursor.closedHand.set()
        }
    }

    override func mouseDragged(with event: NSEvent) {
        let point = NSEvent.mouseLocation
        if let last {
            onDrag(CGVector(dx: point.x - last.x, dy: point.y - last.y))
        }
        last = point
    }

    override func mouseUp(with event: NSEvent) {
        last = nil
        window?.invalidateCursorRects(for: self)
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: cursor)
    }

    private var cursor: NSCursor {
        switch handle {
        case .move: .openHand
        case .topLeft: .frameResize(position: .topLeft, directions: .all)
        case .top: .frameResize(position: .top, directions: .all)
        case .topRight: .frameResize(position: .topRight, directions: .all)
        case .right: .frameResize(position: .right, directions: .all)
        case .bottomRight: .frameResize(position: .bottomRight, directions: .all)
        case .bottom: .frameResize(position: .bottom, directions: .all)
        case .bottomLeft: .frameResize(position: .bottomLeft, directions: .all)
        case .left: .frameResize(position: .left, directions: .all)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        if handle == .move {
            let pill = NSBezierPath(roundedRect: bounds.insetBy(dx: 4, dy: 3), xRadius: (bounds.height - 6) / 2, yRadius: (bounds.height - 6) / 2)
            FloatingPanel.fillNS(SetupFrameChip.opacity, solid: FloatingPanel.solidNS).setFill()
            pill.fill()
            FloatingPanel.edgeNS(increased: NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast).setStroke()
            pill.lineWidth = 1
            pill.stroke()
            NSColor.white.withAlphaComponent(0.85).setFill()
            for row in 0..<2 {
                for column in 0..<4 {
                    let dot = CGRect(x: bounds.midX - 11.5 + CGFloat(column) * 6.5, y: bounds.midY - 3.5 + CGFloat(row) * 5, width: 2.5, height: 2.5)
                    NSBezierPath(ovalIn: dot).fill()
                }
            }
            return
        }
        let side = AreaHandles.diameter
        let circle = NSBezierPath(ovalIn: CGRect(x: bounds.midX - side / 2, y: bounds.midY - side / 2, width: side, height: side))
        NSColor.white.setFill()
        circle.fill()
        Self.line.setStroke()
        circle.lineWidth = 1.5
        circle.stroke()
    }
}

private final class SetupFramePanel: NSPanel {
    private static let dimColor = CGColor(srgbRed: 12 / 255, green: 12 / 255, blue: 16 / 255, alpha: 0.46)
    private let screenFrame: CGRect
    private let chipBounds: CGRect
    private let dim = (0..<4).map { _ in CALayer() }
    private let innerEdge = CALayer()
    private let outerEdge = CALayer()
    private let chip = SetupFrameChip.Model()
    private let chipView: NSView
    private var region = CGRect.zero
    private var avoiding: [CGRect] = []

    init(screen: CGRect, visible: CGRect) {
        screenFrame = screen
        chipBounds = visible.offsetBy(dx: -screen.minX, dy: -screen.minY)
        chipView = NSView(hosting: SetupFrameChip(model: chip), movesWindow: false)
        super.init(contentRect: screen, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .statusBar
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        let content = NSView(frame: CGRect(origin: .zero, size: screen.size))
        content.wantsLayer = true
        for layer in dim {
            layer.backgroundColor = Self.dimColor
            content.layer?.addSublayer(layer)
        }
        innerEdge.borderColor = NSColor.white.withAlphaComponent(0.95).cgColor
        innerEdge.borderWidth = 1
        outerEdge.borderColor = NSColor.black.withAlphaComponent(0.35).cgColor
        outerEdge.borderWidth = 1
        content.layer?.addSublayer(outerEdge)
        content.layer?.addSublayer(innerEdge)
        content.addSubview(chipView)
        contentView = content
        setFrame(screen, display: false)
        chip.onSize = { [weak self] _ in self?.placeChip() }
    }

    func update(region: CGRect, label: String, avoiding: [CGRect]) {
        let origin = screenFrame.origin
        self.region = region.offsetBy(dx: -origin.x, dy: -origin.y)
        self.avoiding = avoiding.map { $0.offsetBy(dx: -origin.x, dy: -origin.y) }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let rects = RecordSetupFrame.dimRects(around: self.region, in: CGRect(origin: .zero, size: screenFrame.size))
        for (index, layer) in dim.enumerated() {
            layer.isHidden = index >= rects.count
            if index < rects.count {
                layer.frame = rects[index]
            }
        }
        innerEdge.frame = self.region.insetBy(dx: -1, dy: -1)
        outerEdge.frame = self.region.insetBy(dx: -2, dy: -2)
        CATransaction.commit()
        chip.text = label
        placeChip()
    }

    private func placeChip() {
        let size = chip.size
        guard size.width > 0 else {
            return
        }
        chipView.frame = AreaLabelPlacement.frame(of: size, for: region, in: chipBounds, avoiding: avoiding).integral
    }
}

private struct SetupFrameChip: View {
    @MainActor @Observable
    final class Model {
        var text = ""
        var size = CGSize.zero
        @ObservationIgnored var onSize: (CGSize) -> Void = { _ in }
    }

    static let opacity = 0.88
    let model: Model

    var body: some View {
        Text(verbatim: model.text)
            .font(.scaled(12, weight: .bold, design: .monospaced, tabular: true))
            .foregroundStyle(.white)
            .lineLimit(1)
            .padding(.vertical, 3)
            .padding(.horizontal, 9)
            .floatingPanel(RoundedRectangle(cornerRadius: 8, style: .circular), opacity: Self.opacity)
            .fixedSize()
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
                model.size = CGSize(width: size.width.rounded(.up), height: size.height.rounded(.up))
                model.onSize(model.size)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .accessibilityHidden(true)
    }
}

private final class SetupBarPanel: FloatingPanelWindow {
    struct Actions {
        let switchMode: @MainActor (CaptureTarget) -> Void
        let toggleCamera: @MainActor () -> Void
        let toggleMicrophone: @MainActor () -> Void
        let microphoneChanged: @MainActor () -> Void
        let toggleCursor: @MainActor () -> Void
        let toggleSystemAudio: @MainActor () -> Void
        let setFrameRate: @MainActor (Int) -> Void
        let resizeCamera: @MainActor (Int) -> Void
        let moveCamera: @MainActor (_ right: CGFloat, _ up: CGFloat) -> Void
        let record: @MainActor () -> Void
        let cancel: @MainActor () -> Void
        let stepFrame: @MainActor (_ right: CGFloat, _ up: CGFloat, _ resizing: Bool) -> Void
    }

    static let gap: CGFloat = 22
    private let actions: Actions
    private var region = CGRect.zero
    private var visibleFrame = CGRect.zero
    var onResize: () -> Void = {}

    override var canBecomeKey: Bool { true }

    init(model: RecordingSetupModel, actions: Actions) {
        self.actions = actions
        super.init(contentRect: NSRect(origin: .zero, size: NSSize(width: 860, height: 52)))
        level = .statusBar
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        contentView = NSView(hosting: SetupBarView(model: model, preview: DevicePreview.setupMicrophone, actions: actions) { [weak self] size in
            self?.fit(size)
        })
        contentView?.layoutSubtreeIfNeeded()
    }

    override func cancelOperation(_ sender: Any?) {
        actions.cancel()
    }

    override func keyDown(with event: NSEvent) {
        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        let step = modifiers.contains(.shift) ? KeyboardArea.fineStep : KeyboardArea.step
        guard let arrow = event.key?.arrow(step: step), modifiers.subtracting([.option, .shift]).isEmpty else {
            super.keyDown(with: event)
            return
        }
        actions.stepFrame(arrow.right, arrow.up, modifiers.contains(.option))
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection([.command, .option, .control]) == .command,
           let arrow = event.key?.arrow(step: event.modifierFlags.contains(.shift) ? KeyboardArea.fineStep : KeyboardArea.step) {
            actions.moveCamera(arrow.right, arrow.up)
            return true
        }
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting(.shift) == .command {
            switch event.charactersIgnoringModifiers {
            case "=", "+":
                actions.resizeCamera(1)
                return true
            case "-":
                actions.resizeCamera(-1)
                return true
            default:
                break
            }
        }
        return super.performKeyEquivalent(with: event)
    }

    func place(below region: CGRect, on screen: NSScreen) {
        self.region = region
        visibleFrame = screen.visibleFrame
        setFrameOrigin(ControlPlacement.origin(for: frame.size, region: region, visible: visibleFrame, gap: Self.gap))
    }

    private func fit(_ size: CGSize) {
        let wanted = NSSize(width: size.width.rounded(.up), height: size.height.rounded(.up))
        guard wanted != frame.size, wanted.width > 0, wanted.height > 0 else {
            return
        }
        let origin = visibleFrame.isEmpty ? frame.origin : ControlPlacement.origin(for: wanted, region: region, visible: visibleFrame, gap: Self.gap)
        setFrame(NSRect(origin: origin, size: wanted), display: true)
        onResize()
    }
}

private struct SetupBarView: View {
    @Bindable var model: RecordingSetupModel
    let preview: DevicePreview
    let actions: SetupBarPanel.Actions
    let onSize: (CGSize) -> Void
    @Environment(\.textSize) private var textSize

    static let toolbarContent: CGFloat = 28
    static let buttonContent: CGFloat = 22

    var body: some View {
        HStack(spacing: 6) {
            ThemeSegmented(selection: Binding(get: { model.mode }, set: { actions.switchMode($0) }), options: CaptureTarget.allCases.map { ($0, $0.title) })
                .themeTip("Switch what to record")
                .accessibilityLabel(Text("What to record"))
            FloatingDivider().padding(.horizontal, 4)
            microphone
            SetupToggle(on: model.cameraOn, title: "Camera", symbol: "video", offSymbol: "video.slash", help: cameraTip, detail: cameraDetail, action: actions.toggleCamera)
                .disabled(model.windowID != nil)
            SetupToggle(on: model.systemAudioOn, title: "Mac sound", symbol: "speaker.wave.2", offSymbol: "speaker.slash", help: "Record the sound other apps on your Mac play", action: actions.toggleSystemAudio)
            SetupToggle(on: model.cursorOn, title: "Cursor", symbol: "cursorarrow", offSymbol: "cursorarrow.slash", help: "Show the pointer in the recording", action: actions.toggleCursor)
            frameRate
            FloatingDivider().padding(.horizontal, 4)
            Button {
                actions.cancel()
            } label: {
                Text("Cancel").frame(minHeight: Self.buttonContent)
            }
            .buttonStyle(ThemeButtonStyle(floating: true))
            .keyboardShortcut(.cancelAction)
            .themeTip("Cancel", key: "Esc")
            Button {
                actions.record()
            } label: {
                HStack(spacing: 8) {
                    RecordDot()
                    Text("Record")
                    Text(verbatim: "↩").font(.scaled(11)).opacity(0.6).accessibilityHidden(true)
                }
                .frame(minHeight: Self.buttonContent)
            }
            .buttonStyle(ThemeButtonStyle(.main, floating: true))
            .keyboardShortcut(.defaultAction)
            .themeTip(recordTip, key: "↩")
            .accessibilityLabel(Text("Record"))
        }
        .padding(7)
        .fixedSize()
        .floatingPanel(RoundedRectangle(cornerRadius: 16, style: .circular))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Check before recording"))
        .accessibilityValue(Text(verbatim: model.frameLabel))
        .accessibilityHint(Text("Arrow keys move the frame and Option-arrow keys resize it."))
        .accessibilityActions {
            let step = KeyboardArea.step
            Button("Move Frame Left") { actions.stepFrame(-step, 0, false) }
            Button("Move Frame Right") { actions.stepFrame(step, 0, false) }
            Button("Move Frame Up") { actions.stepFrame(0, step, false) }
            Button("Move Frame Down") { actions.stepFrame(0, -step, false) }
            Button("Make Frame Wider") { actions.stepFrame(step, 0, true) }
            Button("Make Frame Narrower") { actions.stepFrame(-step, 0, true) }
            Button("Make Frame Taller") { actions.stepFrame(0, step, true) }
            Button("Make Frame Shorter") { actions.stepFrame(0, -step, true) }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { onSize($0) }
    }

    private var microphone: some View {
        let on = model.microphoneOn
        return Button(action: actions.toggleMicrophone) {
            HStack(spacing: 8) {
                Image(systemName: on ? "mic" : "mic.slash")
                    .font(.scaled(13, weight: .semibold))
                    .frame(width: (16 * CGFloat(textSize.scale)).rounded())
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: model.microphoneName)
                        .font(Theme.small)
                        .truncationMode(.tail)
                        .frame(maxWidth: (150 * CGFloat(textSize.scale)).rounded(), alignment: .leading)
                        .fixedSize()
                    MicLevelBars(meter: preview.meter, active: on && preview.isRunning)
                }
            }
            .foregroundStyle(SetupToggle.foreground(on: on))
            .frame(minHeight: Self.toolbarContent)
            .padding(.horizontal, 5)
        }
        .buttonStyle(ThemeButtonStyle(.toolbar, isOn: on, floating: true))
        .themeTip(microphoneTip, detail: microphoneDetail)
        .accessibilityLabel(Text("Microphone"))
        .accessibilityValue((on ? Text("On") : Text("Off")) + Text(verbatim: ", \(model.microphoneName)"))
        .accessibilityAddTraits(.isToggle)
        .onChange(of: model.microphoneID) {
            actions.microphoneChanged()
        }
    }

    private var frameRate: some View {
        ThemeDropdown(title: "Frame rate", entries: model.frameRates.map { fps in
            .item("\(fps) fps", selected: fps == model.fps) { actions.setFrameRate(fps) }
        }) {
            HStack(spacing: 4) {
                Text("\(model.fps) fps")
                    .font(.scaled(12, weight: .bold, design: .monospaced, tabular: true))
                Image(systemName: "chevron.down")
                    .font(.scaled(9, weight: .bold))
                    .opacity(0.7)
            }
            .frame(minHeight: Self.toolbarContent)
            .padding(.horizontal, 3)
        }
        .buttonStyle(ThemeButtonStyle(.toolbar, floating: true))
        .themeTip("Frame rate", detail: "Just for this recording. Settings › Recording sets the one each recording starts with.")
    }

    private var microphoneTip: LocalizedStringResource {
        if model.microphoneOn {
            return "Turn off the microphone"
        }
        return "Record your voice with the microphone"
    }

    private var microphoneDetail: LocalizedStringResource {
        "Settings › Recording picks which microphone."
    }

    private var cameraTip: LocalizedStringResource {
        if model.windowID != nil {
            return "A window recording has no camera bubble"
        }
        return model.cameraOn ? "Hide the camera bubble" : "Show your camera in a bubble"
    }

    private var cameraDetail: LocalizedStringResource? {
        guard model.cameraOn, model.windowID == nil else {
            return nil
        }
        return "Drag the bubble's handle, or press ⌘+ and ⌘−, to change its size."
    }

    private var recordTip: LocalizedStringResource {
        if model.countdownSeconds > 0 {
            return "Start recording after a \(model.countdownSeconds)-second countdown"
        }
        return "Start recording"
    }
}

private struct SetupToggle: View {
    let on: Bool
    let title: LocalizedStringResource
    let symbol: String
    let offSymbol: String
    let help: LocalizedStringResource
    var detail: LocalizedStringResource?
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.textSize) private var textSize

    static func foreground(on: Bool) -> some ShapeStyle {
        on ? AnyShapeStyle(Color.white) : AnyShapeStyle(ContrastAware(standard: .white.opacity(0.7), increased: .white.opacity(0.9)))
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: on ? symbol : offSymbol)
                    .font(.scaled(13, weight: .semibold))
                    .frame(width: (16 * CGFloat(textSize.scale)).rounded())
                ZStack {
                    Text(title).font(Theme.small).hidden()
                    Text(title).font(on ? Theme.small : .scaled(12))
                }
            }
            .modifier(SetupToggleForeground(on: on, enabled: isEnabled))
            .frame(minHeight: SetupBarView.toolbarContent)
            .padding(.horizontal, 5)
        }
        .buttonStyle(ThemeButtonStyle(.toolbar, isOn: on, floating: true))
        .themeTip(help, detail: detail)
        .accessibilityLabel(Text(title))
        .accessibilityValue(on ? Text("On") : Text("Off"))
        .accessibilityAddTraits(.isToggle)
    }
}

private struct SetupToggleForeground: ViewModifier {
    let on: Bool
    let enabled: Bool

    func body(content: Content) -> some View {
        if enabled {
            content.foregroundStyle(SetupToggle.foreground(on: on))
        } else {
            content
        }
    }
}

private struct RecordDot: View {
    @Environment(\.textSize) private var textSize

    var body: some View {
        let side = (13 * CGFloat(textSize.scale)).rounded()
        Circle()
            .fill(Theme.record)
            .inkBorder(Circle(), width: 1.5, color: Color(hex: 0x16161A))
            .frame(width: side, height: side)
            .accessibilityHidden(true)
    }
}

final class CountdownPanel: FloatingPanelWindow {
    enum Kind {
        case screenshot, recording
    }

    private let onCancel: () -> Void

    override var canBecomeKey: Bool { true }

    init(kind: Kind, total: Int, center: CGPoint, remaining: @escaping () -> Int?, onCancel: @escaping () -> Void) {
        self.onCancel = onCancel
        let size = CountdownView.size(kind: kind, textSize: Preferences().textSize)
        let origin = CGPoint(x: (center.x - size.width / 2).rounded(), y: (center.y - size.height / 2).rounded())
        super.init(contentRect: NSRect(origin: origin, size: size))
        level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        contentView = NSView(hosting: CountdownView(kind: kind, total: total, remaining: remaining, onCancel: onCancel))
    }

    override func cancelOperation(_ sender: Any?) {
        onCancel()
    }
}

private struct CountdownView: View {
    let kind: CountdownPanel.Kind
    let total: Int
    let remaining: () -> Int?
    let onCancel: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.textSize) private var textSize

    static let width: CGFloat = 180
    static let ringSize: CGFloat = 92
    static let ringWidth: CGFloat = 6
    static let ringInset: CGFloat = 6
    static let top: CGFloat = 20
    static let bottom: CGFloat = 14
    static let spacing: CGFloat = 12
    static let digits = ScaledFont.scaled(40, weight: .bold, tabular: true)
    static let hintFont = ScaledFont.scaled(12)
    static let buttonFont = Theme.body
    static let buttonPadding: CGFloat = 8

    static func hint(_ kind: CountdownPanel.Kind) -> String? {
        switch kind {
        case .screenshot: String(localized: "Open the menu you need")
        case .recording: nil
        }
    }

    static func size(kind: CountdownPanel.Kind, textSize: TextSize) -> NSSize {
        func lineHeight(_ font: ScaledFont) -> CGFloat {
            NSLayoutManager().defaultLineHeight(for: NSFont.systemFont(ofSize: font.points(textSize))).rounded(.up)
        }
        let scale = CGFloat(textSize.scale)
        var height = top + (ringSize * scale).rounded() + spacing + lineHeight(buttonFont) + buttonPadding * 2 + bottom
        var width = (width * scale).rounded()
        if let hint = hint(kind) {
            height += lineHeight(hintFont) + spacing
            let font = NSFont.systemFont(ofSize: hintFont.points(textSize))
            width = max(width, (hint as NSString).size(withAttributes: [.font: font]).width.rounded(.up) + 32)
        }
        return NSSize(width: width, height: height)
    }

    private var seconds: Int { remaining() ?? 0 }

    private var ringSeconds: Int { max(seconds, 1) }

    private var label: String {
        switch kind {
        case .screenshot: String(localized: "Capturing in \(seconds) seconds")
        case .recording: String(localized: "Recording in \(seconds) seconds")
        }
    }

    var body: some View {
        let scale = CGFloat(textSize.scale)
        let ringSize = (Self.ringSize * scale).rounded()
        let ringWidth = Self.ringWidth * scale
        VStack(spacing: Self.spacing) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(contrast == .increased ? 0.4 : 0.14), lineWidth: ringWidth)
                CountdownArc(
                    from: CountdownRing.fraction(remaining: ringSeconds, of: total),
                    to: CountdownRing.target(remaining: ringSeconds, of: total),
                    drain: Motion.animation(.countdownRing, reduceMotion: reduceMotion),
                    lineWidth: ringWidth
                )
                .id(ringSeconds)
                Text(verbatim: "\(seconds)")
                    .font(Self.digits)
                    .foregroundStyle(.white)
                    .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                    .animation(Motion.animation(.countdownFlip, reduceMotion: reduceMotion), value: seconds)
            }
            .padding(Self.ringInset * scale)
            .frame(width: ringSize, height: ringSize)
            .accessibilityHidden(true)
            if let hint = Self.hint(kind) {
                Text(hint)
                    .font(Self.hintFont)
                    .foregroundStyle(contrast == .increased ? Color.white : FloatingPanel.secondaryText)
                    .lineLimit(1)
                    .accessibilityHidden(true)
            }
            Button("Cancel · Esc") { onCancel() }
                .buttonStyle(ThemeButtonStyle(floating: true))
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel(Text("Cancel"))
        }
        .padding(.top, Self.top)
        .padding(.bottom, Self.bottom)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .floatingPanel(RoundedRectangle(cornerRadius: 22, style: .circular))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(.updatesFrequently)
        .onChange(of: seconds, initial: true) { _, now in
            announce(now)
        }
    }

    private func announce(_ now: Int) {
        guard now > 0 else { return }
        let announcement = now == total ? label : "\(now)"
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [
            .announcement: announcement, .priority: NSAccessibilityPriorityLevel.high.rawValue,
        ])
    }
}

private struct CountdownArc: View {
    let to: Double
    let drain: Animation?
    let lineWidth: CGFloat
    @State private var fraction: Double

    init(from: Double, to: Double, drain: Animation?, lineWidth: CGFloat) {
        self.to = to
        self.drain = drain
        self.lineWidth = lineWidth
        _fraction = State(initialValue: from)
    }

    var body: some View {
        Circle()
            .trim(from: 0, to: fraction)
            .stroke(Theme.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            .rotationEffect(.degrees(-90))
            .onAppear {
                guard let drain else { return }
                withAnimation(drain) { fraction = to }
            }
    }
}

@MainActor
@Observable
final class ScreenshotCountdown {
    private var remaining: Int? {
        didSet { onTick(remaining) }
    }
    private var cancelled = false
    @ObservationIgnored private var panel: CountdownPanel?
    @ObservationIgnored private let onTick: (Int?) -> Void

    init(onTick: @escaping (Int?) -> Void) {
        self.onTick = onTick
    }

    func run(seconds: Int, on screen: NSScreen) async -> Bool {
        remaining = seconds
        let visible = screen.visibleFrame
        let panel = CountdownPanel(kind: .screenshot, total: seconds, center: CGPoint(x: visible.midX, y: visible.minY + 170), remaining: { [weak self] in self?.remaining }) { [weak self] in
            self?.cancelled = true
            self?.remaining = nil
            self?.panel?.orderOut(nil)
        }
        self.panel = panel
        panel.orderFrontRegardless()
        panel.makeKey()
        for second in stride(from: seconds, through: 1, by: -1) {
            remaining = second
            try? await Task.sleep(for: .seconds(1))
            if cancelled || Task.isCancelled {
                remaining = nil
                panel.orderOut(nil)
                return false
            }
        }
        remaining = nil
        panel.orderOut(nil)
        return !cancelled
    }
}
