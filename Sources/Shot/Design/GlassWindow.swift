import AppKit
import ShotCore
import SwiftUI

@MainActor
enum GlassWindow {
    static let trafficLightsWidth: CGFloat = 86
    static let titlebarHeight: CGFloat = 52

    private static let windows = NSHashTable<NSWindow>.weakObjects()
    private static var closeObserver: NSObjectProtocol?
    private static var fullScreenObservers: [NSObjectProtocol] = []

    static var windowIDs: Set<CGWindowID> {
        Set(windows.allObjects.filter { $0.windowNumber > 0 }.map { CGWindowID($0.windowNumber) })
    }

    @discardableResult
    static func make<Content: View>(_ window: NSWindow? = nil, size: NSSize, title: String, resizable: Bool = false, @ViewBuilder content: () -> Content) -> NSWindow {
        let window = window ?? NSWindow()
        var style: NSWindow.StyleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
        if resizable {
            style.insert(.resizable)
        }
        window.styleMask = style
        window.setContentSize(size)
        window.title = title
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.backgroundColor = NSColor(Theme.window)
        window.isReleasedWhenClosed = false
        window.toolbar = makeToolbar()
        window.toolbarStyle = .unified
        window.titlebarSeparatorStyle = .none
        setContent(of: window, content: content)
        window.center()
        track(window)
        return window
    }

    static func setContent<Content: View>(of window: NSWindow, @ViewBuilder content: () -> Content) {
        window.contentView = NSView(hosting: GlassChrome(content: content()), movesWindow: false, safeArea: false)
    }

    static func present(_ window: NSWindow) {
        if window.toolbar == nil, !window.styleMask.contains(.fullScreen) {
            window.toolbar = makeToolbar()
        }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        activateAgainOnceTheActivationPolicyHasSettled()
    }

    private static func activateAgainOnceTheActivationPolicyHasSettled() {
        DispatchQueue.main.async {
            NSApp.activate()
        }
    }

    static func closeAll() {
        for window in windows.allObjects where window.isVisible || window.isMiniaturized {
            window.performClose(nil)
        }
    }

    static func showMostRecent() -> Bool {
        let open = windows.allObjects.filter { $0.isVisible || $0.isMiniaturized }
        let byRecency = NSApp.orderedWindows.filter { window in open.contains { $0 === window } }
        guard let window = byRecency.first ?? open.first else {
            return false
        }
        if window.isMiniaturized {
            window.deminiaturize(nil)
        }
        present(window)
        return true
    }

    private static func makeToolbar() -> NSToolbar {
        NSToolbar(identifier: "glass")
    }

    private static func removeToolbarsInFullScreen() {
        fullScreenObservers = [(NSWindow.willEnterFullScreenNotification, false), (NSWindow.didExitFullScreenNotification, true)].map { name, hasToolbar in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { notification in
                let id = (notification.object as? NSWindow).map(ObjectIdentifier.init)
                MainActor.assumeIsolated {
                    windows.allObjects.first { ObjectIdentifier($0) == id }?.toolbar = hasToolbar ? makeToolbar() : nil
                }
            }
        }
    }

    private static func track(_ window: NSWindow) {
        windows.add(window)
        guard closeObserver == nil else {
            return
        }
        removeToolbarsInFullScreen()
        closeObserver = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: nil, queue: .main) { notification in
            let id = (notification.object as? NSWindow).map(ObjectIdentifier.init)
            MainActor.assumeIsolated {
                guard let closing = windows.allObjects.first(where: { ObjectIdentifier($0) == id }) else {
                    return
                }
                let stillOpen = windows.allObjects.contains { $0 !== closing && ($0.isVisible || $0.isMiniaturized) }
                if !stillOpen {
                    NSApp.setActivationPolicy(.accessory)
                }
            }
        }
    }
}

extension NSView {
    convenience init(hosting rootView: some View, movesWindow: Bool = true, safeArea: Bool = true) {
        self.init()
        let content = rootView.modifier(TextSizeRoot())
        let hosting = movesWindow ? NSHostingView(rootView: content) : StillHostingView(rootView: content) as NSHostingView
        if !safeArea {
            hosting.safeAreaRegions = []
        }
        hosting.sizingOptions = []
        hosting.autoresizingMask = [.width, .height]
        addSubview(hosting)
    }
}

private final class StillHostingView<Content: View>: NSHostingView<Content> {
    override var mouseDownCanMoveWindow: Bool { false }
}

private struct TextSizeRoot: ViewModifier {
    @Setting(PreferenceKey.textSize) private var textSize: TextSize

    func body(content: Content) -> some View {
        content.environment(\.textSize, textSize)
    }
}

private struct GlassChrome<Content: View>: View {
    let content: Content

    var body: some View {
        content
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
            .tipHost()
            .background(alignment: .top) {
                TitleStrip()
                    .frame(height: GlassWindow.titlebarHeight)
            }
            .background(GlassBackdrop())
            .ignoresSafeArea()
    }
}

private struct TitleStrip: View {
    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .gesture(WindowDragGesture())
            .simultaneousGesture(TapGesture().onEnded {
                guard let event = NSApp.currentEvent, event.clickCount == 2, let window = event.window else {
                    return
                }
                switch UserDefaults.standard.string(forKey: "AppleActionOnDoubleClick") {
                case "Minimize": window.performMiniaturize(nil)
                case "None": break
                default: window.performZoom(nil)
                }
            })
            .allowsWindowActivationEvents(true)
    }
}

struct SidebarMaterial: View {
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        if contrast == .increased || reduceTransparency {
            Theme.sidebar
        } else {
            SidebarEffect()
        }
    }
}

private struct SidebarEffect: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .sidebar
        view.blendingMode = .behindWindow
        view.state = .followsWindowActiveState
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

struct SidebarRowBackground: ViewModifier {
    let selected: Bool
    var hovering = false
    var targeted = false
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.control, style: .circular)
        content
            .background {
                if targeted {
                    shape.fill(Theme.selection.opacity(0.18))
                        .inkBorder(shape, width: 1.5, color: Theme.selection)
                } else if selected {
                    shape.fill(Theme.selectedFill)
                        .inkBorder(shape, width: 1, color: contrast == .increased ? Theme.line : .clear)
                } else if hovering {
                    shape.fill(Theme.hover)
                }
            }
    }
}

enum FloatingPanel {
    static let fill = Color(hex: 0x1A1A1E)

    enum Opacity {
        static let standard = 0.86
        static let toast = 0.90
        static let card = 0.92
        static let pinBar = 0.82
        static let cornerButton = 0.78
    }

    static let edge = Color.white.opacity(0.14)
    static let icon = Color.white.opacity(0.82)
    static let offToggle = Color.white.opacity(0.55)
    static let secondaryText = Color.white.opacity(0.75)
    static let divider = Color.white.opacity(0.16)
    static let scrim = Color(hex: 0x121216).opacity(0.46)
    static let cardBehind = Color(hex: 0x2A2A2E)

    static func fillNS(_ opacity: Double, solid: Bool) -> NSColor {
        NSColor(srgbRed: 0x1A / 255, green: 0x1A / 255, blue: 0x1E / 255, alpha: solid ? 1 : opacity)
    }

    static let accentNS = NSColor(srgbRed: 0xF2 / 255, green: 0xCC / 255, blue: 0x4A / 255, alpha: 1)
    static let recordNS = NSColor(srgbRed: 1, green: 0x45 / 255, blue: 0x3A / 255, alpha: 1)

    static func edgeNS(increased: Bool) -> NSColor { NSColor.white.withAlphaComponent(increased ? 0.4 : 0.14) }

    static var shadowNS: NSShadow {
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.38)
        shadow.shadowOffset = NSSize(width: 0, height: -14)
        shadow.shadowBlurRadius = 18
        return shadow
    }

    static var solidNS: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast || NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
    }
}

private struct FloatingPanelSurface<S: InsettableShape>: ViewModifier {
    let shape: S
    let opacity: Double
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let increased = contrast == .increased
        content
            .background(FloatingPanel.fill.opacity(increased || reduceTransparency ? 1 : opacity), in: shape)
            .inkBorder(shape, width: 0.5, color: .white.opacity(increased ? 0.4 : 0.14))
            .environment(\.colorScheme, .dark)
    }
}

extension View {
    func floatingPanel<S: InsettableShape>(_ shape: S, opacity: Double = FloatingPanel.Opacity.standard) -> some View {
        modifier(FloatingPanelSurface(shape: shape, opacity: opacity))
    }
}

class FloatingPanelWindow: NSPanel {
    init(contentRect: NSRect, styleMask: NSWindow.StyleMask = [.borderless, .nonactivatingPanel]) {
        super.init(contentRect: contentRect, styleMask: styleMask, backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
    }

    override func orderFrontRegardless() {
        super.orderFrontRegardless()
        refreshShadow()
    }

    override func orderFront(_ sender: Any?) {
        super.orderFront(sender)
        refreshShadow()
    }

    override func setFrame(_ frameRect: NSRect, display flag: Bool) {
        super.setFrame(frameRect, display: flag)
        refreshShadow()
    }

    func refreshShadow() {
        DispatchQueue.main.async { [weak self] in
            self?.invalidateShadow()
        }
    }
}

struct FloatingDivider: View {
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Rectangle()
            .fill(Color.white.opacity(contrast == .increased ? 0.6 : 0.16))
            .frame(width: 1, height: 22)
            .accessibilityHidden(true)
    }
}
