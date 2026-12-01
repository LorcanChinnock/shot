import AppKit
import ShotCore
import SwiftUI

@MainActor
@Observable
final class MainWindowNavigation {
    enum Page {
        case library, settings
    }

    static let shared = MainWindowNavigation()
    var page: Page = .library
    var showAllCaptures = false
    var settingsMatch = false
    var width = MainWindowLayout.minWidth
    var revealsSidebar = false

    func sidebarFits(width sidebarWidth: Double) -> Bool {
        MainWindowLayout.sidebarFits(windowWidth: width, sidebarWidth: sidebarWidth)
    }

    func showsSidebar(wanted: Bool, width sidebarWidth: Double) -> Bool {
        MainWindowLayout.showsSidebar(windowWidth: width, sidebarWidth: sidebarWidth, wanted: wanted, revealed: revealsSidebar)
    }

    var query: String {
        page == .library ? GalleryController.shared.model.query : SettingsNavigation.shared.query
    }

    var content: MainWindowSearch.Content {
        MainWindowSearch.content(query: query, page: page == .library ? .library : .settings, settingsMatch: settingsMatch, showAllCaptures: showAllCaptures)
    }

    func openLibrary() {
        clearSearch()
        page = .library
    }

    func openSettings(_ section: SettingsSection? = nil) {
        clearSearch()
        if let section {
            SettingsNavigation.shared.open(section)
        }
        page = .settings
    }

    func showAllInLibrary() {
        showAllCaptures = true
        page = .library
    }

    func preview(_ item: GalleryItem) {
        showAllInLibrary()
        GalleryController.shared.model.preview(item)
    }

    func clearSearch() {
        SettingsNavigation.shared.query = ""
        GalleryController.shared.model.query = ""
        showAllCaptures = false
        settingsMatch = false
    }
}

private final class MainWindow: NSWindow {
    var onCommand: ((String, Bool) -> Bool)?
    var onKey: ((NSEvent) -> Bool)?
    var onTextKey: ((NSEvent) -> Bool)?
    var onZoom: ((NSEvent) -> Bool)?

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags.contains(.command), let key = event.charactersIgnoringModifiers?.lowercased(), onCommand?(key, flags.contains(.shift)) == true {
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, firstResponder is NSText, onTextKey?(event) == true {
            return
        }
        if event.type == .magnify || event.type == .scrollWheel, onZoom?(event) == true {
            return
        }
        super.sendEvent(event)
    }

    override func keyDown(with event: NSEvent) {
        if onKey?(event) == true {
            return
        }
        super.keyDown(with: event)
    }
}

@MainActor
enum MainWindowController {
    private(set) static var window: NSWindow?
    private static var contentReleased = false
    static let size = NSSize(width: 1224, height: 764)
    static let minSize = NSSize(width: MainWindowLayout.minWidth, height: 420)
    private static let frameName = "Shot"

    static var windowID: CGWindowID? { window.map { CGWindowID($0.windowNumber) } }

    static func showLibrary() {
        MainWindowNavigation.shared.openLibrary()
        show(timedAs: "gallery")
        window?.makeFirstResponder(nil)
    }

    static func showSettings(section: SettingsSection? = nil) {
        MainWindowNavigation.shared.openSettings(section)
        show(timedAs: "settings")
    }

    private static func show(timedAs page: String) {
        Perf.measureWindowOpen(page)
        if window == nil {
            makeWindow()
        }
        guard let window else {
            return
        }
        if contentReleased {
            GlassWindow.setContent(of: window) { MainWindowView() }
            contentReleased = false
        }
        GlassWindow.present(window)
        window.invalidateShadow()
    }

    private static func makeWindow() {
        let visible = (NSScreen.underPointer ?? NSScreen.screens[0]).visibleFrame
        let window = MainWindow()
        GlassWindow.make(window, size: NSSize(width: min(size.width, visible.width), height: min(size.height, visible.height)), title: String(localized: "Shot"), resizable: true) {
            MainWindowView()
        }
        window.minSize = minSize
        window.setFrameUsingName(frameName)
        window.setFrameAutosaveName(frameName)
        let navigation = MainWindowNavigation.shared
        let gallery = GalleryController.shared
        let showingResults = { navigation.page == .library && navigation.content == .results }
        window.onCommand = { key, shift in
            guard navigation.page == .library, !showingResults() || ["f", "w"].contains(key) else {
                return false
            }
            return gallery.handleCommand(key, shift: shift, in: window)
        }
        window.onTextKey = { event in
            guard navigation.page == .library else {
                return false
            }
            if showingResults(), event.keyCode == 53 {
                navigation.clearSearch()
                window.makeFirstResponder(nil)
                return true
            }
            return gallery.handleKey(event, in: window)
        }
        window.onZoom = { event in
            navigation.page == .library && !showingResults() && gallery.handleZoom(event)
        }
        window.onKey = { event in
            switch navigation.page {
            case .library:
                return !showingResults() && gallery.handleKey(event, in: window)
            case .settings:
                guard event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty else {
                    return false
                }
                return moveBetweenSections(keyCode: event.keyCode, in: window)
            }
        }
        NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main) { _ in
            MainActor.assumeIsolated {
                gallery.model.reload()
            }
        }
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { _ in
            MainActor.assumeIsolated {
                DevicePreview.stopAll()
                gallery.model.stop()
                DispatchQueue.main.async {
                    guard !window.isVisible else {
                        return
                    }
                    window.contentView = NSView()
                    contentReleased = true
                }
            }
        }
        self.window = window
    }

    private static func moveBetweenSections(keyCode: UInt16, in window: NSWindow) -> Bool {
        let navigation = SettingsNavigation.shared
        guard window.isKeyWindow, window.attachedSheet == nil, window.childWindows?.isEmpty ?? true,
              !navigation.recordingShortcut, !(window.firstResponder is NSText) else {
            return false
        }
        switch keyCode {
        case 126: navigation.step(by: -1)
        case 125: navigation.step(by: 1)
        default: return false
        }
        return true
    }
}

private struct MainWindowView: View {
    @Bindable private var navigation = MainWindowNavigation.shared
    private let settings = SettingsNavigation.shared

    var body: some View {
        let model = GalleryController.shared.model
        Group {
            switch navigation.page {
            case .library:
                GalleryRootView(model: model)
            case .settings:
                SettingsView()
            }
        }
        .onGeometryChange(for: Double.self) { $0.size.width } action: { width in
            navigation.width = width
            if navigation.revealsSidebar, MainWindowLayout.sidebarFits(windowWidth: width, sidebarWidth: max(SettingsView.sidebarWidths.upperBound, GalleryModel.sidebarWidths.upperBound)) {
                navigation.revealsSidebar = false
            }
        }
        .onChange(of: model.query) {
            if settings.query != model.query {
                settings.query = model.query
            }
            navigation.showAllCaptures = false
        }
        .onChange(of: settings.query) {
            if model.query != settings.query {
                model.query = settings.query
            }
        }
        .onAppear { model.start() }
        .onDisappear { model.stop() }
        .frame(minWidth: MainWindowController.minSize.width, maxWidth: .infinity, maxHeight: .infinity)
    }
}
