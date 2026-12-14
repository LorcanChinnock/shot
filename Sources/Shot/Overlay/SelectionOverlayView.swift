import AppKit
import QuartzCore
import ShotCore

final class SelectionOverlayView: NSView {
    let display: OverlayDisplay
    private let index: Int
    private unowned let controller: SelectionOverlayController

    private var showMagnifier: Bool { controller.showMagnifier }
    private var showCrosshair: Bool { controller.showCrosshair }
    private var showSizeLabel: Bool { controller.showSizeLabel }
    var pointerIsOnBar: Bool {
        guard let pointer else {
            return false
        }
        return barFrame?.contains(pointer) == true
    }
    private var pointer: CGPoint?
    private var dragStart: CGPoint?
    private(set) var selection: CGRect? {
        didSet {
            if selection != oldValue {
                controller.updateCamera()
            }
        }
    }
    private var isMoving = false
    private var lastDragPoint: CGPoint?
    private var isKeyboardSelection = false
    private enum BarAction: Equatable {
        case mode(CaptureTarget)
        case pageOnly
        case windowShadow
        case scrolling
        case delay
        case magnifier
        case crosshair
        case resolution
        case ratio
        case switchKind
        case microphone
        case camera
    }
    private var barHits: [(rect: CGRect, action: BarAction)] = []
    private var pressedChip: (action: BarAction?, point: CGPoint)?
    private var barPlacement = OverlayBarPlacement.bottom
    private var barFrame: CGRect?
    private var pickedMode: (target: CaptureTarget, box: CGRect)?
    private var modeSlide: (from: CGRect, start: CFTimeInterval)?
    private var modeSlideTask: Task<Void, Never>?
    private var fadedBarFrame: CGRect?
    var barScreenFrame: CGRect? {
        guard let barFrame, let window else {
            return nil
        }
        return window.convertToScreen(convert(barFrame, to: nil))
    }
    private var swallowsMouseUp = false
    private var tipFrame: CGRect?
    private var hoveredChip: BarAction?
    var magnifierImage: CGImage? {
        didSet { needsDisplay = true }
    }

    private static let minimumSize: CGFloat = 4
    private static let orientationLockDistance: CGFloat = 8

    init(frame: NSRect, display: OverlayDisplay, index: Int, controller: SelectionOverlayController) {
        self.display = display
        self.index = index
        self.controller = controller
        super.init(frame: frame)
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
    }

    override func accessibilityLabel() -> String? {
        controller.recording ? String(localized: "Record overlay") : String(localized: "Screenshot overlay")
    }

    override func accessibilityHelp() -> String? {
        hintText
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas {
            removeTrackingArea(area)
        }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect, .cursorUpdate], owner: self))
    }

    override func cursorUpdate(with event: NSEvent) {
        updateCursor(at: convert(event.locationInWindow, from: nil))
    }

    private func updateCursor(at point: CGPoint) {
        guard !controller.showsPermissionCard else {
            return
        }
        (barFrame?.contains(point) == true ? NSCursor.arrow : Self.cursor).set()
    }

    override func mouseEntered(with event: NSEvent) {
        window?.makeKey()
        window?.makeFirstResponder(self)
        controller.pointerEntered(display: index)
        needsDisplay = true
    }

    func targetChanged() {
        selection = nil
        dragStart = nil
        isMoving = false
        isKeyboardSelection = false
        setAccessibilityValue(nil)
        needsDisplay = true
    }

    override func mouseExited(with event: NSEvent) {
        pointer = nil
        hoveredChip = nil
        needsDisplay = true
    }

    override func mouseMoved(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        pointer = point
        updateCursor(at: point)
        let hovered = barHits.first { $0.rect.contains(point) }?.action
        let ontoFadedBar = barFrame == nil && dragStart == nil && fadedBarFrame?.contains(point) == true
        if barFrame?.contains(point) == true || ontoFadedBar {
            controller.revealBar()
        }
        if hovered != hoveredChip {
            hoveredChip = hovered
            needsDisplay = true
        }
        if controller.windowMode {
            controller.releaseKeyboardWindow()
            controller.updateHover()
        } else {
            needsDisplay = true
        }
    }

    override func mouseDown(with event: NSEvent) {
        if controller.showsPermissionCard {
            controller.closePermissionCard()
            swallowsMouseUp = true
            return
        }
        let point = clamped(convert(event.locationInWindow, from: nil))
        pointer = point
        pressedChip = barFrame?.contains(point) == true ? (barHits.first { $0.rect.contains(point) }?.action, point) : nil
        if controller.target != .area {
            return
        }
        if pressedChip != nil {
            dragStart = point
            lastDragPoint = point
            return
        }
        dragStart = point
        lastDragPoint = point
        selection = nil
        isKeyboardSelection = false
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard controller.target == .area, let start = dragStart else {
            return
        }
        let point = clamped(convert(event.locationInWindow, from: nil))
        pointer = point
        if let chip = pressedChip {
            guard hypot(point.x - start.x, point.y - start.y) >= Self.orientationLockDistance else {
                return
            }
            pressedChip = nil
            selection = nil
            isKeyboardSelection = false
        }
        if isMoving, let current = selection, let last = lastDragPoint {
            var moved = current.offsetBy(dx: point.x - last.x, dy: point.y - last.y)
            moved.origin.x = min(max(moved.minX, 0), bounds.width - moved.width)
            moved.origin.y = min(max(moved.minY, 0), bounds.height - moved.height)
            dragStart = CGPoint(x: start.x + moved.minX - current.minX, y: start.y + moved.minY - current.minY)
            selection = moved
        } else {
            selection = shaped(from: start, to: point)
        }
        lastDragPoint = point
        needsDisplay = true
    }

    private func perform(_ action: BarAction) {
        switch action {
        case let .mode(target): controller.setTarget(target)
        case .pageOnly: controller.setPageOnly(!controller.browserMode)
        case .windowShadow: controller.toggleWindowShadow()
        case .scrolling: controller.toggleScrolling()
        case .delay: controller.cycleDelay()
        case .magnifier: controller.toggleMagnifier()
        case .crosshair: controller.toggleCrosshair()
        case .resolution: controller.toggleSizeLabel()
        case .ratio: showRatioMenu()
        case .switchKind: controller.switchKind()
        case .microphone: controller.flip(.microphone)
        case .camera: controller.flip(.camera)
        }
    }

    private func shaped(from start: CGPoint, to point: CGPoint) -> CGRect {
        if let ratio = controller.areaShape.widthOverHeight {
            return Geometry.fitted(from: start, to: point, ratio: ratio, in: bounds)
        }
        return Geometry.normalized(from: start, to: point)
    }

    private func showRatioMenu() {
        guard let box = barHits.first(where: { $0.action == .ratio })?.rect else {
            return
        }
        let shape = controller.areaShape
        let menu = NSMenu()
        menu.autoenablesItems = false
        for (index, ratio) in AspectRatio.allCases.enumerated() {
            let title = AreaShape(ratio: ratio, portrait: shape.portrait).label
            let item = NSMenuItem(title: title, action: #selector(pickRatio(_:)), keyEquivalent: "")
            item.target = self
            item.tag = index
            item.state = ratio == shape.ratio ? .on : .off
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let turn = NSMenuItem(
            title: shape.portrait ? String(localized: "Turn to Landscape") : String(localized: "Turn to Portrait"),
            action: #selector(turnRatio), keyEquivalent: "x"
        )
        turn.keyEquivalentModifierMask = []
        turn.target = self
        turn.isEnabled = shape.turns
        menu.addItem(turn)
        let gap: CGFloat = 6
        let top = barPlacement == .top ? box.minY - gap : box.maxY + gap + menu.size.height
        hoveredChip = nil
        display()
        menu.popUp(positioning: nil, at: CGPoint(x: box.minX, y: top), in: self)
        controller.revealBar()
    }

    @objc private func pickRatio(_ sender: NSMenuItem) {
        setShape { $0.ratio = AspectRatio.allCases[sender.tag] }
    }

    @objc private func turnRatio() {
        setShape { $0.turn() }
    }

    private func setShape(_ change: (inout AreaShape) -> Void) {
        var shape = controller.areaShape
        change(&shape)
        controller.areaShape = shape
        if isKeyboardSelection, let current = selection {
            selection = KeyboardArea.start(at: CGPoint(x: current.midX, y: current.midY), ratio: shape.widthOverHeight, in: bounds)
        }
        if let start = dragStart, let point = lastDragPoint, !isMoving, pressedChip == nil {
            selection = shaped(from: start, to: point)
        }
        announce(String(localized: "Ratio: \(shape.label)"))
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        if swallowsMouseUp {
            swallowsMouseUp = false
            return
        }
        if let chip = pressedChip {
            pressedChip = nil
            dragStart = nil
            if let action = chip.action {
                perform(action)
            }
            return
        }
        if controller.windowMode {
            if let window = controller.hoveredWindow {
                controller.finish(controller.selection(for: window), modifiers: event.modifierFlags)
            }
            return
        }
        if controller.screenMode {
            controller.finish(.fullDisplay(index), modifiers: event.modifierFlags)
            return
        }
        defer {
            dragStart = nil
            isMoving = false
        }
        guard let selection, selection.width >= Self.minimumSize, selection.height >= Self.minimumSize else {
            self.selection = nil
            needsDisplay = true
            return
        }
        controller.finish(.area(display: index, rect: selection, ratio: controller.areaShape.widthOverHeight), modifiers: event.modifierFlags)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if controller.recording, CameraBubble.shared.perform(event) {
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    override func keyDown(with event: NSEvent) {
        if let key = event.key, Self.barKeys.contains(key), !event.isARepeat {
            controller.revealBar()
        }
        switch event.key {
        case .escape:
            controller.finish(nil)
        case .space:
            if dragStart != nil {
                isMoving = true
            } else if !event.isARepeat {
                controller.toggleWindowMode()
            }
        case .tab:
            controller.cycleTarget(backward: event.modifierFlags.contains(.shift))
        case .s:
            controller.toggleScrolling()
        case .d:
            controller.cycleDelay()
        case .m:
            controller.toggleMagnifier()
        case .c:
            controller.toggleCrosshair()
        case .i:
            controller.toggleSizeLabel()
        case .b:
            controller.togglePageOnly()
        case .v where !event.isARepeat:
            controller.switchKind()
        case .w:
            controller.toggleWindowShadow()
        case let key? where key.isArrow && controller.target == .window:
            controller.stepWindow(backward: key == .leftArrow || key == .upArrow)
        case let key? where key.isArrow && controller.target == .area && dragStart == nil:
            nudgeSelection(key, event.modifierFlags)
        case .r where controller.target == .area:
            let backward = event.modifierFlags.contains(.shift)
            setShape { $0.ratio = $0.ratio.next(backward: backward) }
        case .x where controller.target == .area && controller.areaShape.turns:
            setShape { $0.turn() }
        case let key? where key.isReturn && isKeyboardSelection:
            if let selection {
                controller.finish(.area(display: index, rect: selection, ratio: controller.areaShape.widthOverHeight), modifiers: event.modifierFlags)
            }
        case let key? where key.isReturn && controller.windowMode && controller.hoveredWindow != nil:
            if let window = controller.hoveredWindow {
                controller.finish(controller.selection(for: window), modifiers: event.modifierFlags)
            }
        case let key? where key.isReturn && controller.screenMode:
            controller.finish(.fullDisplay(index), modifiers: event.modifierFlags)
        default:
            super.keyDown(with: event)
        }
    }

    private static let barKeys: Set<KeyCode> = [.space, .tab, .s, .d, .m, .c, .i, .b, .w, .r, .x]

    private func nudgeSelection(_ key: KeyCode, _ flags: NSEvent.ModifierFlags) {
        let amount = flags.contains(.shift) ? KeyboardArea.fineStep : KeyboardArea.step
        let offset = key.arrow(step: amount) ?? (right: 0, up: 0)
        let dx = offset.right, dy = offset.up
        let shape = controller.areaShape
        if isKeyboardSelection, let current = selection {
            if flags.contains(.option) {
                selection = KeyboardArea.resized(current, dw: dx, dh: dy, ratio: shape.ratio.value, in: bounds)
            } else {
                selection = KeyboardArea.moved(current, dx: dx, dy: dy, in: bounds)
            }
        } else {
            let centre = pointer ?? CGPoint(x: bounds.midX, y: bounds.midY)
            selection = KeyboardArea.start(at: centre, ratio: shape.widthOverHeight, in: bounds)
            isKeyboardSelection = true
            announce(String(localized: "Area started. Arrow keys move it, Option and arrow keys resize it, Return captures it."))
        }
        if let selection {
            let size = sizeText(of: selection)
            setAccessibilityValue(size)
            if !(NSApp.currentEvent?.isARepeat ?? false) {
                announce(size)
            }
        }
        needsDisplay = true
    }

    func announceWindow() {
        if let details = pickDetails {
            announce("\(details.name), \(details.size)")
        }
    }

    private func announce(_ text: String) {
        NSAccessibility.post(element: self, notification: .announcementRequested, userInfo: [
            .announcement: text,
            .priority: NSAccessibilityPriorityLevel.high.rawValue,
        ])
    }

    private func sizeText(of selection: CGRect) -> String {
        "\(Int((selection.width * display.scale).rounded())) × \(Int((selection.height * display.scale).rounded()))"
    }

    override func keyUp(with event: NSEvent) {
        if event.key == .space {
            isMoving = false
        }
    }

    private func clamped(_ point: CGPoint) -> CGPoint {
        CGPoint(x: min(max(point.x, 0), bounds.width), y: min(max(point.y, 0), bounds.height))
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else {
            return
        }
        ctx.clear(dirtyRect)

        let hole = holeRect()
        let corners = hole.map(pickCorners) ?? .square
        let dim = CGMutablePath()
        dim.addRect(bounds)
        if let hole {
            dim.addPath(corners.outline(of: hole))
        }
        ctx.addPath(dim)
        let dimColor = switch controller.target {
        case .area where hole != nil: Self.areaDim
        case .window where hole != nil: Self.pickDim
        default: NSColor.black.withAlphaComponent(0.1).cgColor
        }
        ctx.setFillColor(dimColor)
        ctx.fillPath(using: .evenOdd)

        if let hole {
            switch controller.target {
            case .area: drawAreaEdge(hole, in: ctx)
            case .window, .screen: drawPickHighlight(hole, corners: corners, in: ctx)
            }
        }

        drawBar(avoiding: hole)
        if let hole, controller.target != .area {
            drawPickLabel(in: hole, in: ctx)
        }
        guard controller.target == .area else {
            return
        }
        let avoiding = barFrame.map { [$0.insetBy(dx: -8, dy: -8)] } ?? []
        let chips = selection.flatMap { drawChips(for: $0, avoiding: avoiding, in: ctx) }
        let dragging = dragStart != nil && selection != nil && !isKeyboardSelection
        guard let pointer, selection == nil || dragging, !pointerIsOnBar else {
            return
        }
        if showCrosshair {
            drawGuides(at: pointer, in: ctx)
        }
        if showMagnifier {
            let start = dragging ? dragStart : nil
            let right = start.map { pointer.x >= $0.x } ?? true
            let up = start.map { pointer.y > $0.y } ?? false
            drawLoupe(at: pointer, right: right, up: up, avoiding: avoiding + (chips.map { [$0] } ?? []), in: ctx)
        }
    }

    private static let areaDim = CGColor(srgbRed: 12 / 255, green: 12 / 255, blue: 16 / 255, alpha: 0.42)

    private func drawAreaEdge(_ area: CGRect, in ctx: CGContext) {
        ctx.setLineWidth(1)
        ctx.setStrokeColor(NSColor.black.withAlphaComponent(0.35).cgColor)
        ctx.stroke(area.insetBy(dx: -1.5, dy: -1.5))
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.95).cgColor)
        ctx.stroke(area.insetBy(dx: -0.5, dy: -0.5))
        let scale = window?.backingScaleFactor ?? 2
        let edge = Theme.inkWidth(1.5, scale: scale)
        let radius = AreaHandles.diameter / 2
        ctx.setLineWidth(edge)
        ctx.setStrokeColor(Self.ink.cgColor)
        ctx.setFillColor(NSColor.white.cgColor)
        for point in AreaHandles.points(around: area) {
            let handle = CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)
            ctx.fillEllipse(in: handle)
            ctx.strokeEllipse(in: handle.insetBy(dx: -edge / 2, dy: -edge / 2))
        }
    }

    private static let pickDim = CGColor(srgbRed: 12 / 255, green: 12 / 255, blue: 16 / 255, alpha: 0.34)

    private func pickCorners(of hole: CGRect) -> CornerRadii {
        switch controller.target {
        case .area:
            return .square
        case .screen:
            let notchHeight = NSScreen.screens.first { $0.frame == display.frame }?.safeAreaInsets.top ?? 0
            return .screen(notchHeight: notchHeight, includesMenuBar: true)
        case .window:
            guard let window = controller.hoveredWindow else {
                return .square
            }
            let frame = controller.appKitFrame(of: window).offsetBy(dx: -display.frame.minX, dy: -display.frame.minY)
            return controller.corners(of: window).clipped(from: frame, to: hole)
        }
    }

    private func drawPickHighlight(_ hole: CGRect, corners: CornerRadii, in ctx: CGContext) {
        let ink = Theme.inkWidth(1.5, scale: window?.backingScaleFactor ?? 2)
        let ring: CGFloat = 3
        func path(_ inset: CGFloat) -> CGPath {
            corners.inset(by: inset).outline(of: hole.insetBy(dx: inset, dy: inset))
        }
        ctx.addPath(path(0))
        ctx.setFillColor(Theme.yellowNS.withAlphaComponent(0.16).cgColor)
        ctx.fillPath()
        guard hole.width > (ring + ink) * 2, hole.height > (ring + ink) * 2 else {
            return
        }
        ctx.addPath(path(0))
        ctx.addPath(path(ring))
        ctx.setFillColor(Theme.yellowNS.cgColor)
        ctx.fillPath(using: .evenOdd)
        ctx.addPath(path(ring))
        ctx.addPath(path(ring + ink))
        ctx.setFillColor(Self.ink.cgColor)
        ctx.fillPath(using: .evenOdd)
    }

    private var pickDetails: (name: String, size: String, shadow: Bool)? {
        if controller.screenMode {
            let name = NSScreen.screens.first { $0.frame == display.frame }?.localizedName ?? String(localized: "Screen")
            return (name, sizeText(of: bounds), false)
        }
        guard let window = controller.hoveredWindow else {
            return nil
        }
        let page = controller.hoveredPageFrame
        let frame = page ?? controller.appKitFrame(of: window)
        return (window.pickName ?? String(localized: "Window"), sizeText(of: frame), page == nil && controller.windowShadow)
    }

    private func drawPickLabel(in hole: CGRect, in ctx: CGContext) {
        guard let details = pickDetails else {
            return
        }
        let textSize = Preferences().textSize
        let increased = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        let truncating = NSMutableParagraphStyle()
        truncating.lineBreakMode = .byTruncatingTail
        let name = NSAttributedString(string: details.name, attributes: [
            .font: NSFont.systemFont(ofSize: textSize.points(13), weight: .semibold), .foregroundColor: NSColor.white, .paragraphStyle: truncating,
        ])
        let sizeLine = details.shadow ? String(localized: "\(details.size) · with shadow") : details.size
        let size = NSAttributedString(string: sizeLine, attributes: [
            .font: NSFont.monospacedSystemFont(ofSize: textSize.points(11.5), weight: .medium),
            .foregroundColor: NSColor.white.withAlphaComponent(increased ? 1 : 0.75),
        ])
        let hintLine = controller.windowMode
            ? [String(localized: "Click or press Return to capture"), String(localized: "Arrows: next window")].joined(separator: " · ")
            : String(localized: "Click or press Return to capture")
        let hint = NSAttributedString(string: hintLine, attributes: [
            .font: NSFont.systemFont(ofSize: textSize.points(12)), .foregroundColor: Self.ink,
        ])

        let maxName = min(textSize.points(420), max(hole.width - 2 * WindowPickLabel.inset - 28, 80))
        let nameSize = CGSize(width: min(name.size().width.rounded(.up), maxName), height: name.size().height.rounded(.up))
        let sizeSize = CGSize(width: size.size().width.rounded(.up), height: size.size().height.rounded(.up))
        let panel = CGSize(width: max(nameSize.width, sizeSize.width) + 28, height: nameSize.height + 2 + sizeSize.height + 16)
        let hintText = hint.size()
        let pill = CGSize(width: hintText.width.rounded(.up) + 20, height: hintText.height.rounded(.up) + 6)
        let disc = textSize.points(64).rounded()
        var avoiding = barFrame.map { [$0.insetBy(dx: -8, dy: -8)] } ?? []
        if let tipFrame {
            avoiding.append(tipFrame)
        }
        let parts = WindowPickLabel.layout(
            icon: CGSize(width: disc, height: disc), name: panel, hint: pill, spacing: textSize.points(10).rounded(),
            target: hole, in: bounds, avoiding: avoiding
        )
        for (part, frame) in parts {
            switch part {
            case .icon:
                drawPanel(frame, radius: frame.height / 2, opacity: FloatingPanel.Opacity.standard, shadow: true, increased: increased, in: ctx)
                let config = NSImage.SymbolConfiguration(pointSize: textSize.points(24), weight: .medium)
                    .applying(NSImage.SymbolConfiguration(paletteColors: [.white]))
                if let camera = NSImage(systemSymbolName: "camera", accessibilityDescription: nil)?.withSymbolConfiguration(config) {
                    let s = camera.size
                    camera.draw(in: CGRect(x: (frame.midX - s.width / 2).rounded(), y: (frame.midY - s.height / 2).rounded(), width: s.width, height: s.height))
                }
            case .name:
                drawPanel(frame, radius: Theme.Radius.panel, opacity: FloatingPanel.Opacity.standard, shadow: false, increased: increased, in: ctx)
                let nameRect = CGRect(x: (frame.midX - nameSize.width / 2).rounded(), y: frame.maxY - 8 - nameSize.height, width: nameSize.width, height: nameSize.height)
                name.draw(with: nameRect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
                size.draw(at: CGPoint(x: (frame.midX - sizeSize.width / 2).rounded(), y: nameRect.minY - 2 - sizeSize.height))
            case .hint:
                let shape = NSBezierPath(roundedRect: frame, xRadius: frame.height / 2, yRadius: frame.height / 2)
                NSColor.white.withAlphaComponent(FloatingPanel.solidNS ? 1 : 0.9).setFill()
                shape.fill()
                if increased {
                    Self.ink.withAlphaComponent(0.4).setStroke()
                    shape.lineWidth = 1
                    shape.stroke()
                }
                hint.draw(at: CGPoint(x: frame.minX + 10, y: (frame.midY - hintText.height / 2).rounded()))
            }
        }
        let spoken = "\(details.name), \(details.size)"
        if accessibilityValue() as? String != spoken {
            setAccessibilityValue(spoken)
        }
    }

    private func holeRect() -> CGRect? {
        if controller.screenMode {
            return pointer == nil ? nil : bounds
        }
        if controller.windowMode {
            guard let window = controller.hoveredWindow else {
                return nil
            }
            let global = controller.hoveredPageFrame ?? controller.appKitFrame(of: window)
            let local = global.offsetBy(dx: -display.frame.minX, dy: -display.frame.minY).intersection(bounds)
            return local.isNull ? nil : local
        }
        return selection
    }

    private func drawGuides(at point: CGPoint, in ctx: CGContext) {
        let x = point.x.rounded() + 0.5
        let y = point.y.rounded() + 0.5
        let gap = Self.cursorSide / 2 + 3
        ctx.move(to: CGPoint(x: 0, y: y))
        ctx.addLine(to: CGPoint(x: x - gap, y: y))
        ctx.move(to: CGPoint(x: x + gap, y: y))
        ctx.addLine(to: CGPoint(x: bounds.width, y: y))
        ctx.move(to: CGPoint(x: x, y: 0))
        ctx.addLine(to: CGPoint(x: x, y: y - gap))
        ctx.move(to: CGPoint(x: x, y: y + gap))
        ctx.addLine(to: CGPoint(x: x, y: bounds.height))
        guard let path = ctx.path else {
            return
        }
        ctx.setLineWidth(3)
        ctx.setStrokeColor(NSColor.black.withAlphaComponent(0.25).cgColor)
        ctx.strokePath()
        ctx.addPath(path)
        ctx.setLineWidth(1)
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.9).cgColor)
        ctx.strokePath()
    }

    private func drawLoupe(at point: CGPoint, right: Bool, up: Bool, avoiding: [CGRect], in ctx: CGContext) {
        guard let image = display.image ?? magnifierImage else {
            return
        }
        let textSize = Preferences().textSize
        let scale = window?.backingScaleFactor ?? 2
        let side = textSize.points(Loupe.side).rounded()
        let inkRing = Theme.inkWidth(1.5, scale: scale)
        let outset = 3 + inkRing
        let loupe = Loupe.frame(side: side, outset: outset, at: point, right: right, up: up, in: bounds, avoiding: avoiding)
        let imageSize = CGSize(width: image.width, height: image.height)
        let pixel = Loupe.pixel(at: point, viewHeight: bounds.height, scale: display.scale, imageSize: imageSize)

        let cell = side / CGFloat(Loupe.cells)
        let hairline = 1 / scale
        LoupeDrawing.draw(
            image, around: pixel, in: loupe, cell: cell, outset: outset, shadowOpacity: 0.4, hairline: hairline, context: ctx
        ) {
            let middle = CGFloat(Loupe.cells / 2)
            let centre = CGRect(x: loupe.minX + middle * cell, y: loupe.minY + middle * cell, width: cell, height: cell)
            ctx.setFillColor(Theme.yellowNS.withAlphaComponent(0.35).cgColor)
            ctx.fill([
                CGRect(x: centre.minX, y: loupe.minY, width: cell, height: centre.minY - loupe.minY),
                CGRect(x: centre.minX, y: centre.maxY, width: cell, height: loupe.maxY - centre.maxY),
                CGRect(x: loupe.minX, y: centre.minY, width: centre.minX - loupe.minX, height: cell),
                CGRect(x: centre.maxX, y: centre.minY, width: loupe.maxX - centre.maxX, height: cell),
            ])
            ctx.setStrokeColor(NSColor.white.cgColor)
            ctx.setLineWidth(hairline)
            ctx.stroke(centre.insetBy(dx: -hairline / 2, dy: -hairline / 2))
            ctx.setStrokeColor(Self.ink.cgColor)
            ctx.setLineWidth(inkRing)
            ctx.stroke(centre.insetBy(dx: inkRing / 2, dy: inkRing / 2))

            let position = NSAttributedString(string: "\(pixel.x), \(pixel.y)", attributes: [
                .font: NSFont.monospacedSystemFont(ofSize: textSize.points(10), weight: .medium), .foregroundColor: NSColor.white,
            ])
            let size = position.size()
            let chip = CGRect(
                x: (loupe.midX - size.width / 2 - 6).rounded(), y: loupe.minY + 10,
                width: size.width.rounded(.up) + 12, height: size.height.rounded(.up) + 2
            )
            FloatingPanel.fillNS(Self.chipOpacity, solid: FloatingPanel.solidNS).setFill()
            NSBezierPath(roundedRect: chip, xRadius: 5, yRadius: 5).fill()
            position.draw(at: CGPoint(x: chip.minX + 6, y: chip.minY + 1))
        }
    }

    private static let ink = Theme.inkNS
    private static let barRadius: CGFloat = 16
    private static let chipOpacity = 0.88

    static let cursor: NSCursor = {
        let side = cursorSide
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { _ in
            let mid = side / 2
            let path = NSBezierPath()
            for (from, to) in [(0, mid - 2), (mid + 2, side)] {
                path.move(to: NSPoint(x: mid, y: from))
                path.line(to: NSPoint(x: mid, y: to))
                path.move(to: NSPoint(x: from, y: mid))
                path.line(to: NSPoint(x: to, y: mid))
            }
            path.lineWidth = 3
            NSColor.white.setStroke()
            path.stroke()
            path.lineWidth = 1.2
            Theme.inkNS.setStroke()
            path.stroke()
            return true
        }
        return NSCursor(image: image, hotSpot: NSPoint(x: side / 2, y: side / 2))
    }()

    private static let cursorSide: CGFloat = 18

    private func drawChips(for area: CGRect, avoiding: [CGRect], in ctx: CGContext) -> CGRect? {
        let shape = controller.areaShape
        guard showSizeLabel || shape.ratio != .free else {
            return nil
        }
        let textSize = Preferences().textSize
        let increased = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        var texts: [NSAttributedString] = []
        if showSizeLabel {
            texts.append(NSAttributedString(string: sizeText(of: area), attributes: [
                .font: NSFont.monospacedSystemFont(ofSize: textSize.points(12), weight: .bold), .foregroundColor: NSColor.white,
            ]))
        }
        let ratioText = switch shape.ratio {
        case .free: String(localized: "Free ratio")
        case _ where shape.turns: String(localized: "\(shape.label) · X turns")
        default: shape.label
        }
        texts.append(NSAttributedString(string: ratioText, attributes: [
            .font: NSFont.systemFont(ofSize: textSize.points(12), weight: .semibold),
            .foregroundColor: NSColor.white.withAlphaComponent(increased ? 1 : 0.75),
        ]))
        let sizes = texts.map { text in
            let size = text.size()
            return CGSize(width: size.width.rounded(.up) + 18, height: size.height.rounded(.up) + 6)
        }
        let spacing: CGFloat = 6
        let height = sizes.map(\.height).max() ?? 0
        let total = CGSize(width: sizes.map(\.width).reduce(0, +) + spacing * CGFloat(sizes.count - 1), height: height)
        let frame = AreaLabelPlacement.frame(of: total, for: area, in: bounds, avoiding: avoiding)
        var x = frame.minX
        for (text, size) in zip(texts, sizes) {
            let chip = CGRect(x: x, y: frame.minY, width: size.width, height: height)
            drawPanel(chip, radius: 8, opacity: Self.chipOpacity, shadow: false, increased: increased, in: ctx)
            text.draw(at: CGPoint(x: chip.minX + 9, y: (chip.midY - text.size().height / 2).rounded()))
            x = chip.maxX + spacing
        }
        return frame
    }

    private var hintText: String {
        var parts: [String]
        switch controller.target {
        case .area:
            parts = [String(localized: "Drag an area"), String(localized: "Arrows: move"), String(localized: "R: ratio (\(controller.areaShape.label))")]
            if controller.areaShape.turns {
                parts.append(String(localized: "X: turn"))
            }
        case .window:
            parts = [String(localized: "Click a window"), String(localized: "Arrows: next window")]
        case .screen:
            parts = [String(localized: "Click a screen")]
        }
        parts.append(String(localized: "Tab: area, window or screen"))
        parts.append(String(localized: "B: leave out browser toolbars"))
        if controller.offersScrolling {
            parts.append(String(localized: "S: scroll"))
        }
        parts.append(String(localized: "M: magnifier"))
        parts.append(String(localized: "C: crosshair"))
        parts.append(String(localized: "I: size"))
        if controller.offersDelay {
            parts.append(String(localized: "D: delay"))
        }
        if controller.offersKindSwitch {
            parts.append(controller.recording ? String(localized: "V: switch to screenshot") : String(localized: "V: switch to record"))
        }
        parts.append(String(localized: "Esc: cancel"))
        return parts.joined(separator: "   ·   ")
    }

    private struct BarButton {
        enum Look {
            case picked
            case plain
            case toggle
        }
        let symbol: String
        var shape: CGFloat?
        let label: String?
        let on: Bool
        let look: Look
        let name: String
        let key: String?
        let action: BarAction
        var tip: String?
    }

    private var barGroups: [[BarButton]] {
        let picked = controller.target
        let modes = CaptureTarget.allCases.map { mode in
            BarButton(
                symbol: Self.symbol(of: mode), label: mode == picked ? mode.title : nil, on: mode == picked,
                look: mode == picked ? .picked : .plain, name: mode.title, key: "Tab", action: .mode(mode)
            )
        }
        var options: [BarButton] = []
        if controller.offersDelay {
            let delay = controller.delay
            options.append(BarButton(
                symbol: "timer", label: delay > 0 ? CaptureDelay.label(delay) : nil, on: delay > 0, look: .plain,
                name: String(localized: "Delay: \(CaptureDelay.label(delay))"), key: "D", action: .delay
            ))
        }
        if controller.offersScrolling {
            let scroll = String(localized: "Scroll")
            options.append(BarButton(symbol: "arrow.up.and.down.text.horizontal", label: nil, on: controller.scrolling, look: .plain, name: scroll, key: "S", action: .scrolling))
        }
        if controller.windowMode {
            let page = String(localized: "Leave out browser toolbars")
            options.append(BarButton(symbol: "globe", label: nil, on: controller.browserMode, look: .plain, name: page, key: "B", action: .pageOnly))
            if !controller.browserMode {
                let shadow = String(localized: "Window shadow")
                options.append(BarButton(symbol: "macwindow", label: nil, on: controller.windowShadow, look: .plain, name: shadow, key: "W", action: .windowShadow))
            }
        }
        if controller.target == .area {
            let shape = controller.areaShape
            options.append(BarButton(
                symbol: "aspectratio", shape: shape.widthOverHeight, label: shape.ratio == .free ? nil : shape.label, on: shape.ratio != .free,
                look: .plain, name: String(localized: "Ratio: \(shape.label)"), key: "R", action: .ratio
            ))
        }
        func toggle(_ symbol: String, _ name: String, _ key: String, on: Bool, _ action: BarAction) -> BarButton {
            BarButton(symbol: symbol, label: nil, on: on, look: .toggle, name: name, key: key, action: action)
        }
        var devices: [BarButton] = []
        if controller.recording {
            let shown = controller.devices
            for device in [RecordingDevice.microphone, .camera] where RecordingDevices.offers(device, for: controller.target) {
                devices.append(deviceButton(device, on: shown.isOn(device, for: controller.target)))
            }
        }
        let aids = [
            toggle("plus.magnifyingglass", String(localized: "Magnifier"), "M", on: controller.showMagnifier, .magnifier),
            toggle("plus", String(localized: "Crosshair"), "C", on: controller.showCrosshair, .crosshair),
            toggle("ruler", String(localized: "Size"), "I", on: controller.showSizeLabel, .resolution),
        ]
        return [modes, options, devices, aids]
    }

    private func deviceButton(_ device: RecordingDevice, on: Bool) -> BarButton {
        let isMicrophone = device == .microphone
        var tip: String?
        if controller.blockedDevice == device {
            tip = isMicrophone
                ? String(localized: "Shot can't use the microphone. Turn it on in System Settings › Privacy & Security › Microphone.")
                : String(localized: "Shot can't use the camera. Turn it on in System Settings › Privacy & Security › Camera.")
        } else if !isMicrophone, let problem = controller.cameraProblem {
            tip = problem
        } else if !isMicrophone, on, CameraBubble.shared.isOpen {
            tip = String(localized: "Camera: drag your picture to place it")
        }
        return BarButton(
            symbol: isMicrophone ? (on ? "mic" : "mic.slash") : (on ? "video" : "video.slash"), label: nil, on: on, look: .toggle,
            name: isMicrophone ? String(localized: "Microphone") : String(localized: "Camera"), key: nil,
            action: isMicrophone ? .microphone : .camera, tip: tip
        )
    }

    private var kindSwitch: BarButton? {
        guard controller.offersKindSwitch else {
            return nil
        }
        let toRecord = !controller.recording
        return BarButton(
            symbol: toRecord ? "record.circle" : "camera", label: nil, on: false, look: .plain,
            name: toRecord ? String(localized: "Switch to Record") : String(localized: "Switch to Screenshot"), key: "V", action: .switchKind
        )
    }

    private static func symbol(of mode: CaptureTarget) -> String {
        switch mode {
        case .area: "viewfinder"
        case .window: "macwindow"
        case .screen: "display"
        }
    }

    private func drawBar(avoiding hole: CGRect?) {
        let previousFrame = barFrame
        barHits = []
        barFrame = nil
        tipFrame = nil
        let opacity = controller.barOpacity
        if opacity == 0, let previousFrame {
            fadedBarFrame = previousFrame
        }
        guard opacity > 0, let window, NSMouseInRect(NSEvent.mouseLocation, window.frame, false),
              let ctx = NSGraphicsContext.current?.cgContext else {
            pickedMode = nil
            return
        }
        let textSize = Preferences().textSize
        let scale = window.backingScaleFactor
        let increased = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        let modeFont = NSFont.systemFont(ofSize: textSize.points(13), weight: .semibold)
        let optionFont = NSFont.monospacedDigitSystemFont(ofSize: textSize.points(12), weight: .semibold)
        let kindFont = NSFont.systemFont(ofSize: textSize.points(12), weight: .semibold)
        let symbolSize = textSize.points(14)
        let height = textSize.points(34).rounded()
        let groups = barGroups

        func icon(_ button: BarButton, _ color: NSColor) -> NSImage? {
            if let shape = button.shape {
                return Self.ratioIcon(shape, side: symbolSize, color: color)
            }
            if button.action == .windowShadow {
                return Self.windowShadowIcon(side: symbolSize, color: color)
            }
            let config = NSImage.SymbolConfiguration(pointSize: symbolSize, weight: button.look == .picked ? .semibold : .medium)
                .applying(NSImage.SymbolConfiguration(paletteColors: [color]))
            return NSImage(systemSymbolName: button.symbol, accessibilityDescription: nil)?.withSymbolConfiguration(config)
        }
        func font(_ button: BarButton) -> NSFont {
            button.look == .picked ? modeFont : optionFont
        }
        func width(_ button: BarButton) -> CGFloat {
            guard let label = button.label else {
                return button.look == .toggle || [.delay, .ratio, .pageOnly, .windowShadow, .scrolling, .switchKind].contains(button.action) ? height : textSize.points(38).rounded()
            }
            let iconWidth = icon(button, .white)?.size.width.rounded(.up) ?? 0
            let labelWidth = (label as NSString).size(withAttributes: [.font: font(button)]).width.rounded(.up)
            let trailing: CGFloat = button.look == .picked ? 12 : 10
            let spacing: CGFloat = button.look == .picked ? 7 : 6
            return 10 + iconWidth + spacing + labelWidth + trailing
        }

        let kind = controller.recording ? String(localized: "Record") : String(localized: "Screenshot")
        let kindText = NSAttributedString(string: kind, attributes: [
            .font: kindFont, .foregroundColor: NSColor.white.withAlphaComponent(increased ? 1 : 0.8),
        ])
        let kindConfig = NSImage.SymbolConfiguration(pointSize: symbolSize, weight: .semibold)
            .applying(NSImage.SymbolConfiguration(paletteColors: [controller.recording ? FloatingPanel.recordNS : FloatingPanel.accentNS]))
        let kindIcon = NSImage(systemSymbolName: controller.recording ? "record.circle" : "camera", accessibilityDescription: nil)?.withSymbolConfiguration(kindConfig)
        let kindIconWidth = kindIcon?.size.width.rounded(.up) ?? 0
        let kindWidth = 10 + kindIconWidth + 7 + kindText.size().width.rounded(.up) + 10
        let widths = groups.map { $0.map(width) }
        let kindSwitch = kindSwitch
        let layout = CaptureBarLayout(
            groups: kindSwitch != nil ? [[kindWidth]] + widths : [[kindWidth] + widths[0]] + widths.dropFirst(), height: height
        )
        let size = layout.size

        let dragging = dragStart != nil && pressedChip == nil && !isKeyboardSelection && selection != nil
        let visible = window.screen.map { screen in
            let dock = controller.shownDock.flatMap { $0.screen == screen.frame ? $0.height : nil }
            return AutoHideDock.visible(screen.visibleFrame.offsetBy(dx: -screen.frame.minX, dy: -screen.frame.minY), in: bounds, shownHeight: dock)
        } ?? bounds
        barPlacement = OverlayBarPlacement.placement(
            for: size, visible: visible, avoiding: aim(hole), camera: cameraFrame, dragging: dragging, current: barPlacement,
            pointerOnBar: dragStart == nil && pointer.map { previousFrame?.contains($0) == true } ?? false
        )
        guard let frame = barPlacement.frame(of: size, visible: visible) else {
            hoveredChip = nil
            pickedMode = nil
            return
        }
        barFrame = frame
        fadedBarFrame = nil
        if opacity < 1 {
            ctx.saveGState()
            ctx.setAlpha(opacity)
            ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        }
        defer {
            if opacity < 1 {
                ctx.endTransparencyLayer()
                ctx.restoreGState()
            }
        }
        drawPanel(frame, radius: min(Self.barRadius, frame.height / 2), opacity: FloatingPanel.Opacity.standard, shadow: true, increased: increased, in: ctx)

        func placed(_ rect: CGRect) -> CGRect {
            rect.offsetBy(dx: frame.minX, dy: frame.minY)
        }
        let kindBox = placed(layout.frames[0][0])
        let switchHovered = kindSwitch != nil && hoveredChip == .switchKind
        if switchHovered {
            let radius = min(Theme.Radius.group, kindBox.height / 2)
            NSColor.white.withAlphaComponent(0.08).setFill()
            NSBezierPath(roundedRect: kindBox, xRadius: radius, yRadius: radius).fill()
        }
        if let kindIcon {
            let size = kindIcon.size
            kindIcon.draw(in: CGRect(x: kindBox.minX + 10, y: (kindBox.midY - size.height / 2).rounded(), width: size.width, height: size.height))
        }
        kindText.draw(at: CGPoint(x: kindBox.minX + 10 + kindIconWidth + 7, y: (kindBox.midY - kindText.size().height / 2).rounded()))

        var tip: (button: BarButton, box: CGRect)?
        var drawn: [BarButton] = []
        if let kindSwitch {
            barHits.append((kindBox, .switchKind))
            drawn.append(kindSwitch)
            if switchHovered {
                tip = (kindSwitch, kindBox)
            }
        }
        let modeRects = kindSwitch == nil ? Array(layout.frames[0].dropFirst()) : layout.frames[1]
        let slidingInk = slidingModeInk(picked: groups[0].firstIndex { $0.look == .picked }.map { modeRects[$0] }).map(placed)
        let rows = [modeRects] + layout.frames.dropFirst(kindSwitch == nil ? 1 : 2)
        for (buttons, rects) in zip(groups.filter { !$0.isEmpty }, rows) {
            for (button, rect) in zip(buttons, rects) {
                let box = placed(rect)
                drawButton(button, in: box, hovered: hoveredChip == button.action, increased: increased, scale: scale, font: font(button), icon: icon, drawsPickedInk: slidingInk == nil)
                barHits.append((box, button.action))
                drawn.append(button)
                if hoveredChip == button.action {
                    tip = (button, box)
                }
            }
        }
        if let slidingInk {
            drawPickedInk(in: slidingInk, scale: scale)
            ctx.saveGState()
            let radius = min(Theme.Radius.group, slidingInk.height / 2)
            NSBezierPath(roundedRect: slidingInk, xRadius: radius, yRadius: radius).addClip()
            for (button, rect) in zip(groups[0], modeRects) {
                drawButton(button, in: placed(rect), hovered: false, increased: increased, scale: scale, font: font(button), icon: icon, contentColor: Self.ink)
            }
            ctx.restoreGState()
        }
        NSColor.white.withAlphaComponent(increased ? 0.6 : 0.16).setFill()
        let dividerHeight = min(22, height - 8)
        for x in layout.dividers {
            NSBezierPath(rect: CGRect(x: frame.minX + x, y: (frame.midY - dividerHeight / 2).rounded(), width: 1, height: dividerHeight)).fill()
        }
        if let tip {
            drawTip(tip.button, over: tip.box, bar: frame, textSize: textSize, increased: increased)
        }
        updateBarElements(drawn, frames: barHits.map(\.rect))
    }

    private func slidingModeInk(picked: CGRect?) -> CGRect? {
        let target = controller.target
        if let picked, let last = pickedMode, last.target != target, !Motion.reduced {
            modeSlide = (slidingInkBox(to: last.box) ?? last.box, CACurrentMediaTime())
            startModeSlide()
        }
        pickedMode = picked.map { (target, $0) }
        guard let picked else {
            modeSlide = nil
            return nil
        }
        let box = slidingInkBox(to: picked)
        if box == nil {
            modeSlide = nil
        }
        return box
    }

    private func slidingInkBox(to target: CGRect) -> CGRect? {
        guard let modeSlide else {
            return nil
        }
        let progress = (CACurrentMediaTime() - modeSlide.start) / Moment.selectionSlide.duration
        guard progress < 1 else {
            return nil
        }
        let p = CGFloat(Moment.slide(progress))
        let from = modeSlide.from
        return CGRect(
            x: from.minX + (target.minX - from.minX) * p, y: target.minY,
            width: from.width + (target.width - from.width) * p, height: target.height
        )
    }

    private func startModeSlide() {
        modeSlideTask?.cancel()
        modeSlideTask = Task { [weak self] in
            let end = CACurrentMediaTime() + Moment.selectionSlide.duration
            while !Task.isCancelled {
                guard let self else {
                    return
                }
                if let barFrame = self.barFrame {
                    self.setNeedsDisplay(barFrame.insetBy(dx: -4, dy: -6))
                } else {
                    self.needsDisplay = true
                }
                guard CACurrentMediaTime() < end else {
                    return
                }
                try? await Task.sleep(for: .milliseconds(8))
            }
        }
    }

    private func drawPickedInk(in box: CGRect, scale: CGFloat) {
        let radius = min(Theme.Radius.group, box.height / 2)
        let line = Theme.inkWidth(1.5, scale: scale)
        let drop = Theme.inkOffset(2, scale: scale)
        NSColor.black.setFill()
        NSBezierPath(roundedRect: box.offsetBy(dx: 0, dy: -drop), xRadius: radius, yRadius: radius).fill()
        FloatingPanel.accentNS.setFill()
        NSBezierPath(roundedRect: box, xRadius: radius, yRadius: radius).fill()
        let outline = NSBezierPath(roundedRect: box.insetBy(dx: line / 2, dy: line / 2), xRadius: radius - line / 2, yRadius: radius - line / 2)
        outline.lineWidth = line
        NSColor.black.setStroke()
        outline.stroke()
    }

    private func drawButton(
        _ button: BarButton, in box: CGRect, hovered: Bool, increased: Bool, scale: CGFloat, font: NSFont, icon: (BarButton, NSColor) -> NSImage?,
        drawsPickedInk: Bool = true, contentColor: NSColor? = nil
    ) {
        let radius = min(Theme.Radius.group, box.height / 2)
        let content: NSColor
        switch button.look {
        case _ where contentColor != nil:
            content = contentColor ?? Self.ink
        case .picked where !drawsPickedInk:
            content = .white
        case .picked:
            drawPickedInk(in: box, scale: scale)
            content = Self.ink
        case .plain, .toggle:
            if button.on || hovered {
                NSColor.white.withAlphaComponent(button.on ? 0.16 : 0.08).setFill()
                NSBezierPath(roundedRect: box, xRadius: radius, yRadius: radius).fill()
            }
            let off: CGFloat = button.look == .toggle ? (increased ? 0.75 : 0.55) : (increased ? 1 : 0.82)
            content = NSColor.white.withAlphaComponent(button.on ? 1 : off)
        }
        var x = box.minX + 10
        if let image = icon(button, content) {
            let size = image.size
            if button.label == nil {
                x = (box.midX - size.width / 2).rounded()
            }
            image.draw(in: CGRect(x: x, y: (box.midY - size.height / 2).rounded(), width: size.width, height: size.height))
            x += size.width.rounded(.up) + (button.look == .picked ? 7 : 6)
        }
        if let label = button.label {
            let text = NSAttributedString(string: label, attributes: [
                .font: font, .foregroundColor: button.look == .picked || contentColor != nil ? content : NSColor.white,
            ])
            text.draw(at: CGPoint(x: x, y: (box.midY - text.size().height / 2).rounded()))
        }
    }

    private static func windowShadowIcon(side: CGFloat, color: NSColor) -> NSImage? {
        let config = NSImage.SymbolConfiguration(pointSize: side, weight: .medium).applying(NSImage.SymbolConfiguration(paletteColors: [color]))
        guard let window = NSImage(systemSymbolName: "macwindow", accessibilityDescription: nil)?.withSymbolConfiguration(config) else {
            return nil
        }
        let offset = (side * 0.25).rounded()
        let radius = side * 0.18
        let front = NSRect(origin: CGPoint(x: 0, y: offset), size: window.size)
        return NSImage(size: NSSize(width: window.size.width + offset, height: window.size.height + offset), flipped: false) { _ in
            color.withAlphaComponent(color.alphaComponent * 0.35).setFill()
            let body = front.offsetBy(dx: offset, dy: -offset).insetBy(dx: side * 0.08, dy: side * 0.1)
            NSBezierPath(roundedRect: body, xRadius: radius, yRadius: radius).fill()
            NSGraphicsContext.current?.compositingOperation = .clear
            NSBezierPath(roundedRect: front.insetBy(dx: side * 0.08, dy: side * 0.1), xRadius: radius, yRadius: radius).fill()
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            window.draw(in: front)
            return true
        }
    }

    private static func ratioIcon(_ widthOverHeight: CGFloat, side: CGFloat, color: NSColor) -> NSImage {
        let line: CGFloat = 1.5
        let room = side - line
        let size = widthOverHeight >= 1
            ? CGSize(width: room, height: room / widthOverHeight)
            : CGSize(width: room * widthOverHeight, height: room)
        return NSImage(size: NSSize(width: side, height: side), flipped: false) { _ in
            let rect = CGRect(x: (side - size.width) / 2, y: (side - size.height) / 2, width: size.width, height: size.height)
            let path = NSBezierPath(roundedRect: rect, xRadius: 2.5, yRadius: 2.5)
            path.lineWidth = line
            color.setStroke()
            path.stroke()
            return true
        }
    }

    private func drawPanel(_ frame: CGRect, radius: CGFloat, opacity: Double, shadow: Bool, increased: Bool, in ctx: CGContext) {
        let shape = NSBezierPath(roundedRect: frame, xRadius: radius, yRadius: radius)
        if shadow {
            ctx.saveGState()
            let outside = NSBezierPath(rect: bounds)
            outside.append(shape)
            outside.windingRule = .evenOdd
            outside.addClip()
            FloatingPanel.shadowNS.set()
            NSColor.black.setFill()
            shape.fill()
            ctx.restoreGState()
        }
        FloatingPanel.fillNS(opacity, solid: FloatingPanel.solidNS).setFill()
        shape.fill()
        let edgeWidth = 1 / (window?.backingScaleFactor ?? 2)
        let edge = NSBezierPath(roundedRect: frame.insetBy(dx: edgeWidth / 2, dy: edgeWidth / 2), xRadius: radius - edgeWidth / 2, yRadius: radius - edgeWidth / 2)
        FloatingPanel.edgeNS(increased: increased).setStroke()
        edge.lineWidth = edgeWidth
        edge.stroke()
    }

    private func drawTip(_ button: BarButton, over box: CGRect, bar: CGRect, textSize: TextSize, increased: Bool) {
        guard let ctx = NSGraphicsContext.current?.cgContext else {
            return
        }
        let name = NSAttributedString(string: button.tip ?? button.name, attributes: [
            .font: NSFont.systemFont(ofSize: textSize.points(12)), .foregroundColor: NSColor.white,
        ])
        let key = button.key.map {
            NSAttributedString(string: $0, attributes: [
                .font: NSFont.monospacedSystemFont(ofSize: textSize.points(10.5), weight: .bold), .foregroundColor: NSColor.white,
            ])
        }
        let nameSize = name.size()
        let keySize = key?.size() ?? .zero
        let capWidth = key == nil ? 0 : keySize.width.rounded(.up) + 10
        let width = key == nil ? 9 + nameSize.width.rounded(.up) + 9 : 9 + nameSize.width.rounded(.up) + 8 + capWidth + 9
        let height = max(nameSize.height, keySize.height).rounded(.up) + 8
        let x = min(max(box.midX - width / 2, 8), bounds.width - width - 8).rounded()
        let y = barPlacement == .top ? bar.minY - 8 - height : bar.maxY + 8
        let tip = CGRect(x: x, y: y, width: width, height: height)
        tipFrame = tip
        drawPanel(tip, radius: 8, opacity: Self.tipOpacity, shadow: false, increased: increased, in: ctx)
        name.draw(at: CGPoint(x: tip.minX + 9, y: (tip.midY - nameSize.height / 2).rounded()))
        guard let key else {
            return
        }
        let capY = (tip.midY - keySize.height / 2).rounded()
        let cap = CGRect(x: tip.minX + 9 + nameSize.width.rounded(.up) + 8, y: capY, width: capWidth, height: keySize.height.rounded(.up))
        NSColor.white.withAlphaComponent(0.16).setFill()
        NSBezierPath(roundedRect: cap, xRadius: 4, yRadius: 4).fill()
        key.draw(at: CGPoint(x: cap.minX + 5, y: cap.minY))
    }

    private static let tipOpacity = 0.92

    private var barElements: [NSAccessibilityElement] = []
    private var barElementState: [String] = []

    private func updateBarElements(_ buttons: [BarButton], frames: [CGRect]) {
        let state = zip(buttons, frames).map { "\($0.name)|\($0.on)|\($0.tip ?? "")|\($1)" }
        guard state != barElementState else {
            return
        }
        barElementState = state
        barElements = zip(buttons, frames).map { button, frame in
            let action = button.action
            let element = BarElement { [weak self] in
                self?.controller.revealBar()
                self?.perform(action)
            }
            if case .mode = action {
                element.setAccessibilityRole(.radioButton)
                element.setAccessibilityValue(button.on ? 1 : 0)
            } else if action == .ratio {
                element.setAccessibilityRole(.popUpButton)
            } else if button.look == .toggle || action == .scrolling || action == .pageOnly || action == .windowShadow {
                element.setAccessibilityRole(.checkBox)
                element.setAccessibilitySubrole(.toggle)
                element.setAccessibilityValue(button.on ? 1 : 0)
            } else {
                element.setAccessibilityRole(.button)
            }
            element.setAccessibilityLabel(button.name)
            if let tip = button.tip {
                element.setAccessibilityHelp(tip)
            } else if let key = button.key {
                element.setAccessibilityHelp(String(localized: "Key: \(key)"))
            }
            element.setAccessibilityFrameInParentSpace(frame)
            element.setAccessibilityParent(self)
            return element
        }
    }

    override func accessibilityChildren() -> [Any]? {
        barElements
    }

    private var cameraFrame: CGRect? {
        guard controller.recording, let frame = CameraBubble.shared.visibleFrame else {
            return nil
        }
        return frame.offsetBy(dx: -display.frame.minX, dy: -display.frame.minY)
    }

    private func aim(_ hole: CGRect?) -> OverlayBarPlacement.Aim? {
        guard let hole else {
            return nil
        }
        switch controller.target {
        case .area: return .area(hole)
        case .window: return .target(hole)
        case .screen: return nil
        }
    }
}

private final class BarElement: NSAccessibilityElement {
    private let press: @MainActor @Sendable () -> Void

    init(press: @escaping @MainActor @Sendable () -> Void) {
        self.press = press
        super.init()
    }

    override func accessibilityPerformPress() -> Bool {
        let press = press
        MainActor.assumeIsolated {
            press()
        }
        return true
    }
}
