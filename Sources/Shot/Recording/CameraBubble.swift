import AppKit
import AVFoundation
import os
import ShotCore

private let log = Logger.shot("camera")

enum CameraError: LocalizedError {
    case noCamera
    case cannotUseCamera
    case regionTooSmall

    var errorDescription: String? {
        switch self {
        case .noCamera: String(localized: "No camera found")
        case .cannotUseCamera: String(localized: "The camera is in use or unavailable")
        case .regionTooSmall: String(localized: "The area is too small for the camera bubble")
        }
    }
}

@MainActor
final class CameraBubble {
    static let shared = CameraBubble()
    private static let warmUpTimeout: Duration = .milliseconds(1500)
    private static let previewFirstFrameAllowance: Duration = .milliseconds(100)

    private var panel: CameraBubblePanel?
    private var session: AVCaptureSession?
    private var opening: Task<Void, any Error>?

    var windowID: CGWindowID? { panel.map { CGWindowID($0.windowNumber) } }
    var isOpen: Bool { panel != nil }
    var isVisible: Bool { panel?.isVisible ?? false }
    var visibleFrame: CGRect? { isVisible ? panel?.frame : nil }
    var onChange: () -> Void = {} {
        didSet { panel?.onChange = onChange }
    }

    var showsHandle = false {
        didSet { panel?.showsHandle = showsHandle }
    }

    func perform(_ event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        guard modifiers.subtracting(.shift) == .command else {
            return false
        }
        if let arrow = event.key?.arrow(step: modifiers.contains(.shift) ? KeyboardArea.fineStep : KeyboardArea.step) {
            panel?.nudge(right: arrow.right, up: arrow.up)
            return true
        }
        switch event.charactersIgnoringModifiers {
        case "=", "+": panel?.step(by: 1)
        case "-": panel?.step(by: -1)
        default: return false
        }
        return true
    }

    func move(by delta: CGVector) {
        guard let panel else {
            return
        }
        panel.setFrameOrigin(CGPoint(x: panel.frame.minX + delta.dx, y: panel.frame.minY + delta.dy))
    }

    func setRegion(_ region: CGRect) {
        panel?.keepInside(region)
    }

    @discardableResult
    func showFromPreferences(in region: CGRect) async -> Bool {
        guard await AVCaptureDevice.requestAccess(for: .video) else {
            Toast.error("Shot can't use the camera. Turn it on in System Settings › Privacy & Security › Camera.")
            return false
        }
        do {
            try await open(in: region, level: .statusBar).value
            if isOpen, !isVisible {
                throw CameraError.regionTooSmall
            }
        } catch is CancellationError {
            return isVisible
        } catch CameraError.regionTooSmall {
            hide()
            Toast.error(CameraError.regionTooSmall.localizedDescription)
        } catch {
            hide()
            Toast.error("Camera unavailable: \(error.localizedDescription)")
        }
        return isVisible
    }

    func open(in region: CGRect, level: NSWindow.Level) -> Task<Void, any Error> {
        if let opening {
            follow(region, level: level)
            return opening
        }
        let panel = CameraBubblePanel(region: region)
        panel.showsHandle = showsHandle
        panel.onChange = onChange
        self.panel = panel
        follow(region, level: level)
        let task = Task { try await start(on: panel) }
        opening = task
        return task
    }

    func follow(_ region: CGRect, level: NSWindow.Level) {
        guard let panel else {
            return
        }
        let wasVisible = panel.isVisible
        let oldLevel = panel.level
        panel.level = level
        guard panel.follow(region) else {
            panel.orderOut(nil)
            return
        }
        if !wasVisible || oldLevel != level {
            panel.orderFrontRegardless()
        }
    }

    private func start(on panel: CameraBubblePanel) async throws {
        guard let device = CaptureDevices.device(id: Preferences().cameraDeviceID, for: .video) else {
            throw CameraError.noCamera
        }
        let warmUp = CameraWarmUp(device: device)
        let box = try await Task.detached { try Self.session(feeding: warmUp) }.value
        try Task.checkCancellation()
        session = box.session
        panel.attach(box.session)
        await Task.detached { box.session.startRunning() }.value
        guard !Task.isCancelled else {
            Task.detached { box.session.stopRunning() }
            throw CancellationError()
        }
        await warmUp.wait(upTo: Self.warmUpTimeout)
        warmUp.output.setSampleBufferDelegate(nil, queue: nil)
        try await Task.sleep(for: Self.previewFirstFrameAllowance)
        panel.revealPicture()
        log.notice("Camera bubble live: \(device.localizedName, privacy: .public)")
    }

    private nonisolated static func session(feeding warmUp: CameraWarmUp) throws -> SessionBox {
        let session = AVCaptureSession()
        session.sessionPreset = .high
        let input = try AVCaptureDeviceInput(device: warmUp.device)
        guard session.canAddInput(input) else {
            throw CameraError.cannotUseCamera
        }
        session.addInput(input)
        warmUp.output.alwaysDiscardsLateVideoFrames = true
        if session.canAddOutput(warmUp.output) {
            warmUp.output.setSampleBufferDelegate(warmUp, queue: DispatchQueue(label: "camera-warm-up"))
            session.addOutput(warmUp.output)
        } else {
            warmUp.finish()
        }
        return SessionBox(session: session)
    }

    func hide() {
        opening?.cancel()
        opening = nil
        panel?.orderOut(nil)
        panel = nil
        if let session {
            let box = SessionBox(session: session)
            Task.detached { box.session.stopRunning() }
        }
        session = nil
    }
}

private final class CameraWarmUp: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    private static let framesNeeded = 5

    let device: AVCaptureDevice
    let output = AVCaptureVideoDataOutput()
    private let lock = NSLock()
    private var frames = 0
    private var done = false
    private var continuation: CheckedContinuation<Void, Never>?

    init(device: AVCaptureDevice) {
        self.device = device
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        lock.lock()
        frames += 1
        let ready = frames >= Self.framesNeeded && !device.isAdjustingExposure
        lock.unlock()
        if ready {
            finish()
        }
    }

    func wait(upTo timeout: Duration) async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            lock.lock()
            if done {
                lock.unlock()
                continuation.resume()
                return
            }
            self.continuation = continuation
            lock.unlock()
            Task {
                try? await Task.sleep(for: timeout)
                self.finish()
            }
        }
    }

    func finish() {
        lock.lock()
        done = true
        let waiting = continuation
        continuation = nil
        lock.unlock()
        waiting?.resume()
    }
}

private final class CameraBubblePanel: NSPanel {
    private static let figureShare: CGFloat = 0.5
    private static let revealDuration: CFTimeInterval = 0.25

    private let previewLayer = AVCaptureVideoPreviewLayer()
    private let figureLayer = CALayer()
    private let videoLayer = CALayer()
    private let ringLayer = CAShapeLayer()
    private let contrastLayer = CAShapeLayer()
    private let handleLayer = CAShapeLayer()
    private let bubbleView = BubbleView()
    private(set) var size: CameraBubbleSize
    var onChange: () -> Void = {}
    private var region: CGRect

    var showsHandle = false {
        didSet {
            guard showsHandle != oldValue else {
                return
            }
            layoutLayers()
        }
    }

    init(region: CGRect) {
        let prefs = Preferences()
        size = prefs.cameraSize
        self.region = region
        let circle = prefs.cameraPlace.circle(diameter: prefs.cameraSize.diameter, in: region, inset: CameraBubbleStyle.inset)
        super.init(contentRect: Self.windowFrame(forCircle: circle), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .statusBar
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]

        previewLayer.videoGravity = .resizeAspectFill
        previewLayer.opacity = 0
        let figure = NSImage.SymbolConfiguration(pointSize: CameraBubbleSize.large.diameter * Self.figureShare, weight: .regular)
            .applying(NSImage.SymbolConfiguration(paletteColors: [.white.withAlphaComponent(0.45)]))
        figureLayer.contents = NSImage(systemSymbolName: "person.fill", accessibilityDescription: nil)?.withSymbolConfiguration(figure)
        figureLayer.contentsGravity = .resizeAspect
        bubbleView.panel = self
        bubbleView.wantsLayer = true
        for layer in [contrastLayer, ringLayer, videoLayer, handleLayer] {
            bubbleView.layer?.addSublayer(layer)
        }
        videoLayer.addSublayer(figureLayer)
        videoLayer.addSublayer(previewLayer)
        videoLayer.masksToBounds = true
        videoLayer.backgroundColor = CGColor(srgbRed: 58 / 255, green: 58 / 255, blue: 63 / 255, alpha: 1)
        ringLayer.fillColor = NSColor.white.cgColor
        contrastLayer.fillColor = nil
        contrastLayer.strokeColor = Theme.inkNS.cgColor
        handleLayer.fillColor = NSColor.white.cgColor
        handleLayer.strokeColor = Theme.inkNS.cgColor
        contentView = bubbleView
        layoutLayers()
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(displayOptionsChanged), name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
    }

    deinit {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    @objc private func displayOptionsChanged() {
        layoutLayers()
    }

    func attach(_ session: AVCaptureSession) {
        previewLayer.session = session
        if let connection = previewLayer.connection, connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = true
        }
    }

    func revealPicture() {
        CATransaction.begin()
        CATransaction.setDisableActions(Motion.reduced)
        CATransaction.setAnimationDuration(Self.revealDuration)
        previewLayer.opacity = 1
        CATransaction.commit()
    }

    func follow(_ region: CGRect) -> Bool {
        let prefs = Preferences()
        let inset = CameraBubbleStyle.inset
        guard let fitted = CameraBubbleSize.fitting(prefs.cameraSize, in: region, inset: inset) else {
            return false
        }
        size = fitted
        self.region = region
        place(prefs.cameraPlace.circle(diameter: fitted.diameter, in: region, inset: inset))
        return true
    }

    func keepInside(_ region: CGRect) {
        self.region = region
        place(circle)
    }

    func rememberPlace() {
        let prefs = Preferences()
        prefs.cameraPlace = prefs.cameraPlace.moved(to: circle, in: region, inset: CameraBubbleStyle.inset)
    }

    private static func windowFrame(forCircle circle: CGRect) -> CGRect {
        circle.insetBy(dx: -CameraBubbleStyle.margin, dy: -CameraBubbleStyle.margin)
    }

    var circle: CGRect {
        frame.insetBy(dx: CameraBubbleStyle.margin, dy: CameraBubbleStyle.margin)
    }

    var handleCenter: CGPoint? {
        guard showsHandle else {
            return nil
        }
        let center = CameraBubbleLayout.handleCenter(for: circle, in: region)
        return CGPoint(x: center.x - frame.minX, y: center.y - frame.minY)
    }

    var handleOnRight: Bool {
        CameraBubbleLayout.handleCenter(for: circle, in: region).x > circle.midX
    }

    private func layoutLayers() {
        let scale = backingScaleFactor
        let margin = CameraBubbleStyle.margin
        let ring = CameraBubbleStyle.ringWidth
        let local = CGRect(x: margin, y: margin, width: size.diameter, height: size.diameter)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        videoLayer.frame = local
        videoLayer.cornerRadius = size.diameter / 2
        previewLayer.frame = videoLayer.bounds
        let figureInset = size.diameter * (1 - Self.figureShare) / 2
        figureLayer.frame = videoLayer.bounds.insetBy(dx: figureInset, dy: figureInset)
        ringLayer.path = CGPath(ellipseIn: local.insetBy(dx: -ring, dy: -ring), transform: nil)
        let edge = Theme.inkWidth(CameraBubbleStyle.contrastEdgeWidth, scale: scale)
        contrastLayer.lineWidth = edge
        contrastLayer.path = CGPath(ellipseIn: local.insetBy(dx: -ring - edge / 2, dy: -ring - edge / 2), transform: nil)
        contrastLayer.isHidden = !NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        if let center = handleCenter {
            let width = Theme.inkWidth(CameraBubbleStyle.handleEdgeWidth, scale: scale)
            let side = CameraBubbleStyle.handleDiameter + width
            handleLayer.lineWidth = width
            handleLayer.path = CGPath(ellipseIn: CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side), transform: nil)
            handleLayer.isHidden = false
        } else {
            handleLayer.isHidden = true
        }
        CATransaction.commit()
        invalidateShadow()
        invalidateCursorRects(for: bubbleView)
        bubbleView.updateAccessibility(size: size)
    }

    private func place(_ circle: CGRect) {
        setFrame(Self.windowFrame(forCircle: CameraBubbleLayout.clamped(circle, in: region, inset: CameraBubbleStyle.inset)), display: true)
        layoutLayers()
        onChange()
    }

    @discardableResult
    func nudge(right: CGFloat, up: CGFloat) -> Bool {
        let before = frame.origin
        place(circle.offsetBy(dx: right, dy: up))
        guard frame.origin != before else {
            return false
        }
        rememberPlace()
        if !(NSApp.currentEvent?.isARepeat ?? false) {
            NSAccessibility.post(element: bubbleView, notification: .announcementRequested, userInfo: [.announcement: String(localized: "Camera bubble moved"), .priority: NSAccessibilityPriorityLevel.low.rawValue])
        }
        return true
    }

    func place(windowOrigin origin: CGPoint) {
        let margin = CameraBubbleStyle.margin
        place(CGRect(x: origin.x + margin, y: origin.y + margin, width: size.diameter, height: size.diameter))
    }

    func resize(to newSize: CameraBubbleSize, remember: Bool) {
        if remember {
            SettingsStore.shared.set(newSize.rawValue, forKey: PreferenceKey.cameraSize)
        }
        guard newSize != size else {
            return
        }
        let circle = circle
        size = newSize
        place(CameraBubbleLayout.resized(circle, to: size.diameter))
        if remember {
            rememberPlace()
        }
    }

    func cycleSize() {
        resize(to: CameraBubbleSize.fitting(size.next, in: region, inset: CameraBubbleStyle.inset) == size.next ? size.next : .small, remember: true)
    }

    @discardableResult
    func step(by step: Int) -> Bool {
        guard let next = size.stepped(by: step), CameraBubbleSize.fitting(next, in: region, inset: CameraBubbleStyle.inset) == next else {
            return false
        }
        resize(to: next, remember: true)
        return true
    }

    func canStep(by step: Int) -> Bool {
        guard let next = size.stepped(by: step) else {
            return false
        }
        return CameraBubbleSize.fitting(next, in: region, inset: CameraBubbleStyle.inset) == next
    }

    func resizeTarget(at pointer: CGPoint) -> CameraBubbleSize? {
        CameraBubbleLayout.resizeTarget(pointer: pointer, circle: circle, region: region, inset: CameraBubbleStyle.inset)
    }
}

private final class BubbleView: NSView {
    weak var panel: CameraBubblePanel?
    private enum Drag {
        case move(grab: CGVector)
        case resize(start: CameraBubbleSize)
    }
    private var drag: Drag?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private func onHandle(_ point: CGPoint) -> Bool {
        guard let center = panel?.handleCenter else {
            return false
        }
        let half = CameraBubbleStyle.handleHitSize / 2
        return abs(point.x - center.x) <= half && abs(point.y - center.y) <= half
    }

    override func mouseDown(with event: NSEvent) {
        guard let panel else {
            return
        }
        let point = convert(event.locationInWindow, from: nil)
        if onHandle(point) {
            drag = .resize(start: panel.size)
        } else if event.clickCount == 2 {
            drag = nil
            panel.cycleSize()
        } else {
            let mouse = NSEvent.mouseLocation
            drag = .move(grab: CGVector(dx: mouse.x - panel.frame.minX, dy: mouse.y - panel.frame.minY))
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let panel, let drag else {
            return
        }
        let mouse = NSEvent.mouseLocation
        switch drag {
        case .move(let grab):
            panel.place(windowOrigin: CGPoint(x: mouse.x - grab.dx, y: mouse.y - grab.dy))
        case .resize:
            if let target = panel.resizeTarget(at: mouse) {
                panel.resize(to: target, remember: false)
            }
        }
    }

    override func mouseUp(with event: NSEvent) {
        switch drag {
        case .move:
            panel?.rememberPlace()
        case .resize(let start):
            if let panel, panel.size != start {
                panel.resize(to: panel.size, remember: true)
                panel.rememberPlace()
            }
        case nil:
            break
        }
        drag = nil
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .openHand)
        if let panel, let center = panel.handleCenter {
            let half = CameraBubbleStyle.handleHitSize / 2
            let rect = CGRect(x: center.x - half, y: center.y - half, width: half * 2, height: half * 2)
            addCursorRect(rect, cursor: .frameResize(position: panel.handleOnRight ? .bottomRight : .bottomLeft, directions: .all))
        }
    }

    func updateAccessibility(size: CameraBubbleSize) {
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel(String(localized: "Camera bubble"))
        setAccessibilityValue(size.title)
        setAccessibilityHelp(String(localized: "Drag to move it, or press Command and an arrow key before recording starts. Double-click to change its size."))
        var actions: [NSAccessibilityCustomAction] = []
        let step = KeyboardArea.step
        for (name, right, up) in [(String(localized: "Move Left"), -step, 0.0), (String(localized: "Move Right"), step, 0.0),
                                  (String(localized: "Move Up"), 0.0, step), (String(localized: "Move Down"), 0.0, -step)] {
            actions.append(NSAccessibilityCustomAction(name: name) { [weak self] in
                self?.panel?.nudge(right: right, up: up) ?? false
            })
        }
        if panel?.canStep(by: 1) == true {
            actions.append(NSAccessibilityCustomAction(name: String(localized: "Make larger")) { [weak self] in
                self?.panel?.step(by: 1) ?? false
            })
        }
        if panel?.canStep(by: -1) == true {
            actions.append(NSAccessibilityCustomAction(name: String(localized: "Make smaller")) { [weak self] in
                self?.panel?.step(by: -1) ?? false
            })
        }
        setAccessibilityCustomActions(actions)
    }

    override func accessibilityPerformIncrement() -> Bool {
        panel?.step(by: 1) ?? false
    }

    override func accessibilityPerformDecrement() -> Bool {
        panel?.step(by: -1) ?? false
    }
}

extension CameraBubbleSize {
    var title: String {
        switch self {
        case .small: String(localized: "Small")
        case .medium: String(localized: "Medium")
        case .large: String(localized: "Large")
        }
    }
}
