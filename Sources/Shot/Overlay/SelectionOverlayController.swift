import AppKit
import AVFoundation
import os
import ShotCore

private let log = Logger.shot("overlay")

struct OverlayDisplay {
    let frame: CGRect
    let scale: CGFloat
    let image: CGImage?
}

enum OverlaySelection {
    case area(display: Int, rect: CGRect, ratio: CGFloat?)
    case window(WindowInfo)
    case page(WindowInfo, PageInsets)
    case fullDisplay(Int)
}

struct OverlayResult {
    let selection: OverlaySelection?
    let modifiers: NSEvent.ModifierFlags
    let delay: Int
    let scrolling: Bool
    let target: CaptureTarget
    let windowShadow: Bool
    let devices: RecordingDevices
    var switchesKind = false
}

final class OverlayPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

@MainActor
final class SelectionOverlayController {
    private(set) var target: CaptureTarget
    var windowMode: Bool { target == .window }
    private(set) var pageOnly = Preferences().browserPageOnly
    var browserMode: Bool { windowMode && pageOnly && Permissions.hasAccessibility }
    private(set) var windowShadow = Preferences().windowShadow
    var screenMode: Bool { target == .screen }
    let recording: Bool
    let offersKindSwitch: Bool
    private var switchesKind = false
    private(set) static weak var current: SelectionOverlayController?
    private(set) var delay = 0
    let offersDelay: Bool
    let offersScrolling: Bool
    private(set) var scrolling = false
    let windows: [WindowInfo]
    let isLive: Bool
    private(set) var hoveredWindow: WindowInfo? {
        didSet { measureHoveredCorners() }
    }
    private var measuredCorners: [UInt32: CornerRadii] = [:]
    private var cornerTasks: [UInt32: Task<Void, Never>] = [:]
    private static let cornersUntilMeasured = CornerRadii.uniform(Theme.Radius.panel)
    private(set) var hoveredPage: CGRect?
    var areaShape = AreaShape() {
        didSet {
            for view in views {
                view.needsDisplay = true
            }
        }
    }
    private var pageCache: [UInt32: CGRect?] = [:]
    private var isWindowPinned = false
    private var panels: [OverlayPanel] = []
    private var permissionCard: BrowserPermissionCard?
    private(set) var shownDock: (screen: CGRect, height: CGFloat)?
    var showsPermissionCard: Bool { permissionCard != nil }
    private var views: [SelectionOverlayView] = []
    private var continuation: CheckedContinuation<OverlaySelection?, Never>?
    private var magnifierTask: Task<Void, Never>?
    private(set) var showMagnifier = Preferences().showMagnifier
    private(set) var showCrosshair = Preferences().showCrosshair
    private(set) var showSizeLabel = Preferences().showSizeLabel
    private(set) var barOpacity: CGFloat = 1
    private(set) var devices: RecordingDevices
    private(set) var blockedDevice: RecordingDevice?
    private(set) var cameraProblem: String?
    private var pointedDisplay = 0
    private static let cameraLevel = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1)
    private var askingForAccess = false
    private var barTimer: Task<Void, Never>?
    private static let barLinger: Duration = .seconds(4)
    private var endModifiers: NSEvent.ModifierFlags = []

    private init(target: CaptureTarget, offersDelay: Bool, offersScrolling: Bool, recording: Bool, offersKindSwitch: Bool, windows: [WindowInfo], isLive: Bool, devices: RecordingDevices) {
        self.devices = devices
        self.target = target
        self.recording = recording
        self.offersKindSwitch = offersKindSwitch
        self.offersDelay = offersDelay
        self.offersScrolling = offersScrolling
        self.windows = windows
        self.isLive = isLive
    }

    static func select(displays: [OverlayDisplay], target: CaptureTarget, windows: [WindowInfo], isLive: Bool = false) async -> OverlaySelection? {
        await select(displays: displays, target: target, offersDelay: false, windows: windows, isLive: isLive).selection
    }

    static func select(
        displays: [OverlayDisplay], target: CaptureTarget, offersDelay: Bool, offersScrolling: Bool = false, recording: Bool = false,
        offersKindSwitch: Bool = false, devices: RecordingDevices? = nil, windows: [WindowInfo], isLive: Bool = false
    ) async -> OverlayResult {
        let controller = SelectionOverlayController(
            target: target, offersDelay: offersDelay, offersScrolling: offersScrolling, recording: recording, offersKindSwitch: offersKindSwitch,
            windows: windows, isLive: isLive, devices: devices ?? RecordingDevices(prefs: Preferences())
        )
        current = controller
        defer {
            if current === controller {
                current = nil
            }
        }
        let selection = await withCheckedContinuation { continuation in
            controller.continuation = continuation
            controller.show(displays)
            if isLive, Preferences().showMagnifier {
                controller.loadMagnifierImages()
            }
        }
        controller.magnifierTask?.cancel()
        for task in controller.cornerTasks.values {
            task.cancel()
        }
        controller.barTimer?.cancel()
        withExtendedLifetime(controller) {}
        return OverlayResult(
            selection: selection, modifiers: controller.endModifiers, delay: controller.delay, scrolling: controller.scrolling, target: controller.target,
            windowShadow: controller.windowShadow, devices: controller.devices, switchesKind: controller.switchesKind
        )
    }

    private func show(_ displays: [OverlayDisplay]) {
        shownDock = Self.autoHideDockIfShowing()
        for (index, display) in displays.enumerated() {
            let panel = OverlayPanel(contentRect: display.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            panel.level = .screenSaver
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            panel.isOpaque = display.image != nil
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.acceptsMouseMovedEvents = true
            panel.isReleasedWhenClosed = false
            let bounds = NSRect(origin: .zero, size: display.frame.size)
            let view = SelectionOverlayView(frame: bounds, display: display, index: index, controller: self)
            view.autoresizingMask = [.width, .height]
            let content = NSView(frame: bounds)
            content.wantsLayer = true
            if let image = display.image {
                let frozen = NSImageView(frame: bounds)
                frozen.image = NSImage(cgImage: image, size: bounds.size)
                frozen.imageScaling = .scaleAxesIndependently
                frozen.autoresizingMask = [.width, .height]
                content.addSubview(frozen)
            }
            content.addSubview(view)
            panel.contentView = content
            panel.setFrame(display.frame, display: false)
            panels.append(panel)
            views.append(view)
        }
        for panel in panels {
            panel.orderFrontRegardless()
        }
        let pointer = NSEvent.mouseLocation
        let keyPanel = panels.first { NSMouseInRect(pointer, $0.frame, false) } ?? panels.first
        pointedDisplay = panels.firstIndex { $0 === keyPanel } ?? 0
        if let keyPanel {
            keyPanel.makeKey()
            keyPanel.makeFirstResponder(views.first { $0.window === keyPanel })
        }
        updateHover(redraw: true)
        SelectionOverlayView.cursor.set()
        revealBar()
        if recording {
            CameraBubble.shared.showsHandle = true
            CameraBubble.shared.onChange = { [weak self] in self?.redrawAll() }
            updateCamera()
        }
    }

    func pointerEntered(display index: Int) {
        guard index != pointedDisplay else {
            return
        }
        pointedDisplay = index
        updateCamera()
    }

    func updateCamera() {
        guard recording, continuation != nil else {
            return
        }
        let bubble = CameraBubble.shared
        guard devices.isOn(.camera, for: target), cameraProblem == nil, Self.access(to: .camera) == .granted, let region = cameraRegion else {
            bubble.hide()
            return
        }
        guard !bubble.isOpen else {
            bubble.follow(region, level: Self.cameraLevel)
            return
        }
        let opening = bubble.open(in: region, level: Self.cameraLevel)
        Task { [weak self] in
            do {
                try await opening.value
            } catch is CancellationError {
                return
            } catch {
                log.error("Camera preview failed: \(error.localizedDescription, privacy: .public)")
                self?.cameraFailed(error)
            }
        }
    }

    private func cameraFailed(_ error: any Error) {
        guard continuation != nil else {
            return
        }
        cameraProblem = error.localizedDescription
        CameraBubble.shared.hide()
        redrawAll()
    }

    private var cameraRegion: CGRect? {
        guard views.indices.contains(pointedDisplay) else {
            return nil
        }
        let view = views[pointedDisplay]
        let display = view.display.frame
        if let selection = view.selection {
            return selection.offsetBy(dx: display.minX, dy: display.minY)
        }
        return NSScreen.screens.first { $0.frame == display }?.fullCaptureFrame ?? display
    }

    private static func autoHideDockIfShowing() -> (screen: CGRect, height: CGFloat)? {
        let dock = UserDefaults(suiteName: "com.apple.dock")
        guard let height = AutoHideDock.height(
            autohide: dock?.bool(forKey: "autohide") ?? false,
            orientation: dock?.string(forKey: "orientation"),
            tileSize: (dock?.object(forKey: "tilesize") as? NSNumber).map { CGFloat($0.doubleValue) }
        ) else {
            return nil
        }
        let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
        let dockWindow = windows.first {
            $0[kCGWindowOwnerName as String] as? String == "Dock" && $0[kCGWindowLayer as String] as? Int == Int(CGWindowLevelForKey(.dockWindow))
        }
        guard let bounds = dockWindow?[kCGWindowBounds as String] as? NSDictionary, let frame = CGRect(dictionaryRepresentation: bounds) else {
            return nil
        }
        return (Geometry.flip(frame, primaryHeight: NSScreen.screens.first?.frame.height ?? 0), height)
    }

    func revealBar() {
        barOpacity = 1
        barTimer?.cancel()
        barTimer = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.barLinger)
                guard let self, !Task.isCancelled else {
                    return
                }
                if views.contains(where: \.pointerIsOnBar) {
                    continue
                }
                await fadeOutBar()
                return
            }
        }
        redrawAll()
    }

    private func fadeOutBar() async {
        let clock = ContinuousClock()
        let start = clock.now
        let fade = Duration.seconds(Motion.reduced ? Moment.reducedFade : Moment.panelArrive.duration)
        while !Task.isCancelled {
            let progress = min((clock.now - start) / fade, 1)
            barOpacity = CGFloat(1 - progress)
            redrawAll()
            if progress >= 1 {
                return
            }
            try? await Task.sleep(for: .milliseconds(16))
        }
    }

    private func redrawAll() {
        for view in views {
            view.needsDisplay = true
        }
    }

    func toggleMagnifier() {
        showMagnifier.toggle()
        if showMagnifier, isLive, magnifierTask == nil {
            loadMagnifierImages()
        }
        redrawAll()
    }

    func toggleCrosshair() {
        showCrosshair.toggle()
        redrawAll()
    }

    func toggleSizeLabel() {
        showSizeLabel.toggle()
        redrawAll()
    }

    private func loadMagnifierImages() {
        magnifierTask = Task {
            let frozen: [FrozenDisplay]
            do {
                frozen = try await DisplayCapturer.captureForMagnifier()
            } catch is CancellationError {
                return
            } catch {
                log.error("Magnifier capture failed: \(error.localizedDescription, privacy: .public)")
                return
            }
            for view in views {
                view.magnifierImage = frozen.first { $0.frame == view.display.frame }?.image
            }
        }
    }

    func toggleWindowMode() {
        setTarget(windowMode ? .area : .window)
    }

    func cycleTarget(backward: Bool) {
        setTarget(target.next(backward: backward))
    }

    func setTarget(_ newTarget: CaptureTarget) {
        guard newTarget != target else {
            return
        }
        target = newTarget
        isWindowPinned = false
        for view in views {
            view.targetChanged()
        }
        updateCamera()
        updateHover(redraw: true)
    }

    func togglePageOnly() {
        if setPageOnly(!browserMode) {
            setTarget(.window)
        }
    }

    func toggleWindowShadow() {
        guard windowMode, !browserMode else {
            return
        }
        windowShadow.toggle()
        for view in views {
            view.needsDisplay = true
        }
    }

    @discardableResult
    func setPageOnly(_ on: Bool) -> Bool {
        if on, !Permissions.hasAccessibility {
            showPermissionCard()
            return false
        }
        guard pageOnly != on else {
            return true
        }
        pageOnly = on
        isWindowPinned = false
        if windowMode {
            updateHover(redraw: true)
        }
        return true
    }

    private func showPermissionCard() {
        if let permissionCard {
            permissionCard.makeKey()
            return
        }
        let pointer = NSEvent.mouseLocation
        guard let view = views.first(where: { $0.window.map { NSMouseInRect(pointer, $0.frame, false) } ?? false }) ?? views.first,
              let screen = view.window?.frame else {
            return
        }
        let card = BrowserPermissionCard(bar: view.barScreenFrame, screen: screen, actions: .init(
            useWindow: { [weak self] in
                self?.closePermissionCard()
                self?.setPageOnly(false)
                self?.setTarget(.window)
            },
            grant: { [weak self] in
                self?.finish(nil)
                Permissions.requestAccessibility()
            },
            close: { [weak self] in self?.closePermissionCard() }
        ))
        permissionCard = card
        card.orderFrontRegardless()
        card.makeKey()
        card.announce()
        NSCursor.arrow.set()
    }

    func closePermissionCard() {
        guard let card = permissionCard else {
            return
        }
        permissionCard = nil
        card.orderOut(nil)
        let pointer = NSEvent.mouseLocation
        if let panel = panels.first(where: { NSMouseInRect(pointer, $0.frame, false) }) ?? panels.first {
            panel.makeKey()
            panel.makeFirstResponder(views.first { $0.window === panel })
        }
        SelectionOverlayView.cursor.set()
        revealBar()
    }

    func toggleScrolling() {
        guard offersScrolling else {
            return
        }
        scrolling.toggle()
        for view in views {
            view.needsDisplay = true
        }
    }

    func flip(_ device: RecordingDevice) {
        guard recording, RecordingDevices.offers(device, for: target), !askingForAccess else {
            return
        }
        blockedDevice = nil
        if device == .camera {
            cameraProblem = nil
        }
        switch devices.flip(device, for: target, access: Self.access(to: device)) {
        case .turnOff:
            devices[device] = false
        case .turnOn:
            devices[device] = true
        case .ask:
            Task { await askForAccess(to: device) }
        case .blocked:
            blockedDevice = device
        }
        updateCamera()
        redrawAll()
    }

    private func askForAccess(to device: RecordingDevice) async {
        askingForAccess = true
        let levels = panels.map(\.level)
        for panel in panels {
            panel.level = .normal
        }
        let granted = await AVCaptureDevice.requestAccess(for: Self.mediaType(of: device))
        askingForAccess = false
        guard continuation != nil else {
            return
        }
        for (panel, level) in zip(panels, levels) {
            panel.level = level
            panel.orderFrontRegardless()
        }
        let pointer = NSEvent.mouseLocation
        if let panel = panels.first(where: { NSMouseInRect(pointer, $0.frame, false) }) ?? panels.first {
            panel.makeKey()
            panel.makeFirstResponder(views.first { $0.window === panel })
        }
        SelectionOverlayView.cursor.set()
        if granted {
            devices[device] = true
        } else {
            blockedDevice = device
        }
        updateCamera()
        revealBar()
    }

    private static func mediaType(of device: RecordingDevice) -> AVMediaType {
        device == .microphone ? .audio : .video
    }

    private static func access(to device: RecordingDevice) -> MediaAccess {
        switch AVCaptureDevice.authorizationStatus(for: mediaType(of: device)) {
        case .authorized: .granted
        case .notDetermined: .undetermined
        default: .blocked
        }
    }

    func cycleDelay() {
        guard offersDelay else {
            return
        }
        delay = CaptureDelay.next(after: delay)
        for view in views {
            view.needsDisplay = true
        }
    }

    func updateHover(redraw: Bool = false) {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        let point = Geometry.flip(NSEvent.mouseLocation, primaryHeight: primaryHeight)
        guard !isWindowPinned else {
            return
        }
        let hovered = windowMode ? WindowInfo.topmost(at: point, in: windows) : nil
        let page = browserMode ? hovered.flatMap { pageRect(of: $0) } : nil
        guard redraw || hovered != hoveredWindow || page != hoveredPage else {
            return
        }
        hoveredWindow = hovered
        hoveredPage = page
        for view in views {
            view.needsDisplay = true
        }
    }

    func releaseKeyboardWindow() {
        isWindowPinned = false
    }

    func stepWindow(backward: Bool) {
        let visible = windows.filter { window in
            panels.contains { $0.frame.intersects(appKitFrame(of: window)) }
        }
        guard !visible.isEmpty else {
            return
        }
        let current = hoveredWindow.flatMap { hovered in visible.firstIndex { $0 == hovered } }
        let next: Int
        if let current {
            next = (current + (backward ? visible.count - 1 : 1)) % visible.count
        } else {
            next = backward ? visible.count - 1 : 0
        }
        hoveredWindow = visible[next]
        hoveredPage = browserMode ? pageRect(of: visible[next]) : nil
        isWindowPinned = true
        for view in views {
            view.needsDisplay = true
        }
        views.first?.announceWindow()
    }

    func corners(of window: WindowInfo) -> CornerRadii {
        measuredCorners[window.windowID] ?? Self.cornersUntilMeasured
    }

    private func measureHoveredCorners() {
        guard let id = hoveredWindow?.windowID, cornerTasks[id] == nil else {
            return
        }
        cornerTasks[id] = Task { [weak self] in
            do {
                let corners = try await WindowCapturer.corners(windowID: id)
                guard let self, !Task.isCancelled else {
                    return
                }
                measuredCorners[id] = corners
                redrawAll()
            } catch {
                log.debug("Couldn't measure the corners of window \(id): \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    private func pageRect(of window: WindowInfo) -> CGRect? {
        guard Permissions.hasAccessibility else {
            return nil
        }
        if let cached = pageCache[window.windowID] {
            return cached
        }
        let page = BrowserPageFinder.page(of: window)
        pageCache[window.windowID] = .some(page)
        return page
    }

    var hoveredPageFrame: CGRect? {
        hoveredPage.map { Geometry.flip($0, primaryHeight: NSScreen.screens.first?.frame.height ?? 0) }
    }

    func selection(for window: WindowInfo) -> OverlaySelection {
        guard browserMode, let page = hoveredPage else {
            return .window(window)
        }
        return .page(window, PageInsets(window: window.frame, page: page))
    }

    func appKitFrame(of window: WindowInfo) -> CGRect {
        Geometry.flip(window.frame, primaryHeight: NSScreen.screens.first?.frame.height ?? 0)
    }

    func switchKind() {
        guard offersKindSwitch, continuation != nil else {
            return
        }
        switchesKind = true
        finish(nil)
    }

    func finish(_ selection: OverlaySelection?, modifiers: NSEvent.ModifierFlags = []) {
        guard let continuation else {
            return
        }
        self.continuation = nil
        endModifiers = modifiers
        if recording {
            CameraBubble.shared.onChange = {}
            if selection == nil {
                CameraBubble.shared.hide()
            }
        }
        permissionCard?.orderOut(nil)
        permissionCard = nil
        for panel in panels {
            panel.orderOut(nil)
            panel.close()
        }
        panels.removeAll()
        views.removeAll()
        NSCursor.arrow.set()
        continuation.resume(returning: selection)
    }
}
