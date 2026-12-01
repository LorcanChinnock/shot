import AppKit
import Observation
import ShotCore
import os

private let log = Logger.shot("menu-bar")

@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private let state: AppState
    private let coordinator: CaptureCoordinator
    private let recent = RecentCapturesStore()
    private let recentRow = RecentRowView()
    private var visibilityObservation: NSKeyValueObservation?
    private lazy var recentItems: [NSMenuItem] = {
        let thumbnails = NSMenuItem(title: String(localized: "Recent captures"), action: nil, keyEquivalent: "")
        thumbnails.view = recentRow
        return [.separator(), .sectionHeader(title: String(localized: "Recent")), thumbnails]
    }()

    init(state: AppState, coordinator: CaptureCoordinator) {
        self.state = state
        self.coordinator = coordinator
        super.init()
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
        statusItem.behavior = .removalAllowed
        recentRow.onOpen = { [weak self] item in self?.open(item) }
        recent.onChange = { [weak self] in self?.showRecent() }
        updateIcon()
        observeRemoval()
        recent.refresh()
    }

    private func updateIcon() {
        withObservationTracking {
            let image: NSImage
            if state.isRecording, let seconds = state.recordingSeconds {
                image = BrandMark.timerImage(seconds: seconds, paused: state.isPaused, pulse: state.menuBar.pulse)
                statusItem.length = NSStatusItem.variableLength
            } else {
                image = BrandMark.menuBarImage(
                    iconState, updateAvailable: Updater.shared.pendingVersion != nil,
                    flip: state.menuBar.flip, pulse: state.menuBar.pulse
                )
                statusItem.length = NSStatusItem.squareLength
            }
            statusItem.button?.image = image
            statusItem.button?.setAccessibilityLabel(image.accessibilityDescription)
            let visible = MenuBar.showsIcon(
                setting: SettingsStore.shared.value(forKey: PreferenceKey.showsMenuBarIcon) as? Bool ?? true,
                isCountingDown: state.countdown != nil,
                isRecording: state.isRecording,
                updatePending: Updater.shared.pendingVersion != nil
            )
            if statusItem.isVisible != visible {
                log.notice("Menu bar icon \(visible ? "shown" : "hidden", privacy: .public)")
                statusItem.isVisible = visible
            }
        } onChange: { [weak self] in
            Task { @MainActor in self?.updateIcon() }
        }
    }

    private func observeRemoval() {
        visibilityObservation = statusItem.observe(\.isVisible, options: [.new]) { _, change in
            guard change.newValue == false else {
                return
            }
            Task { @MainActor in SettingsStore.shared.set(false, forKey: PreferenceKey.showsMenuBarIcon) }
        }
    }

    private var iconState: BrandMark.State {
        if state.isPaused {
            return .paused
        }
        if state.isRecording {
            return .recording
        }
        if let seconds = state.countdown {
            return .countdown(seconds)
        }
        return .idle
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if state.isRecording {
            menu.addItem(row(String(localized: "Stop Recording"), symbol: "stop.circle", tint: .record, combo: hotkey(.record)) { [weak self] in
                self?.coordinator.perform(.record)
            })
            let pause = state.isPaused ? String(localized: "Resume Recording") : String(localized: "Pause Recording")
            menu.addItem(row(pause, symbol: state.isPaused ? "play.circle" : "pause.circle") { [weak self] in
                self?.coordinator.togglePause()
            })
            if coordinator.recordingHasMicrophone {
                let muted = coordinator.isMicrophoneMuted
                menu.addItem(row(muted ? String(localized: "Unmute Microphone") : String(localized: "Mute Microphone"), symbol: muted ? "mic" : "mic.slash") { [weak self] in
                    self?.coordinator.toggleMute()
                })
            }
            if coordinator.canToggleRecordingCamera {
                let on = coordinator.isRecordingCameraOn
                menu.addItem(row(on ? String(localized: "Hide Camera") : String(localized: "Show Camera"), symbol: on ? "video.slash" : "video") { [weak self] in
                    self?.coordinator.toggleCamera()
                })
            }
            menu.addItem(row(String(localized: "Discard Recording"), symbol: "trash") { [weak self] in
                self?.coordinator.stopRecording(discard: true)
            })
            menu.addItem(.separator())
        }
        menu.addItem(action(.screenshot, symbol: ShotAction.screenshot.symbol))
        if !state.isRecording {
            menu.addItem(action(.record, symbol: ShotAction.record.symbol, tint: .record))
            menu.addItem(action(.pickColor, symbol: ShotAction.pickColor.symbol))
        }
        menu.addItem(row(String(localized: "Gallery"), symbol: "square.grid.2x2") {
            MainWindowController.showLibrary()
        })

        recentItems.forEach(menu.addItem)
        showRecent()

        menu.addItem(.separator())
        let settings = row(String(localized: "Settings…"), symbol: nil) { MainWindowController.showSettings() }
        settings.keyEquivalent = ","
        menu.addItem(settings)
        menu.addItem(updateRow())
        let quit = row(String(localized: "Quit Shot"), symbol: nil) { NSApp.terminate(nil) }
        quit.keyEquivalent = "q"
        menu.addItem(quit)
    }

    func menuWillOpen(_ menu: NSMenu) {
        recent.refresh()
    }

    func menuDidClose(_ menu: NSMenu) {
        recentRow.menuClosed()
    }

    func menu(_ menu: NSMenu, willHighlight item: NSMenuItem?) {
        guard let rowItem = recentItems.last else {
            return
        }
        let byKeyboard = item === rowItem && NSApp.currentEvent?.type == .keyDown
        recentRow.isHighlighted = byKeyboard
        if item === rowItem {
            rowItem.submenu = byKeyboard ? recentList() : nil
        }
    }

    private func recentList() -> NSMenu {
        let list = NSMenu(title: String(localized: "Recent captures"))
        for entry in recent.entries {
            let item = MenuActionItem(title: entry.item.recentLabel) { [weak self] in self?.open(entry.item) }
            item.image = Self.listThumbnail(entry.thumbnail?.image)
            item.toolTip = entry.item.name
            list.addItem(item)
        }
        return list
    }

    private static func listThumbnail(_ image: NSImage?) -> NSImage {
        NSImage(size: NSSize(width: 30, height: 20), flipped: false) { rect in
            RecentThumbnailView.drawPicture(image, in: rect, radius: Theme.Radius.tiny)
            return true
        }
    }

    private func showRecent() {
        recentRow.entries = recent.entries
        recentItems.forEach { $0.isHidden = recent.entries.isEmpty }
    }

    private func open(_ item: GalleryItem) {
        menu.cancelTracking()
        coordinator.annotate(item.url)
    }

    private func updateRow() -> NSMenuItem {
        let updater = Updater.shared
        if let version = updater.pendingVersion {
            return row(String(localized: "Update to Shot \(version)…"), symbol: nil) { updater.checkForUpdates() }
        }
        let item = row(String(localized: "Check for Updates…"), symbol: nil) { updater.checkForUpdates() }
        item.isEnabled = updater.canCheckForUpdates
        return item
    }

    private func hotkey(_ action: ShotAction) -> KeyCombo? {
        Preferences().hotkey(for: action)
    }

    private func action(_ action: ShotAction, symbol: String, tint: Tint? = nil) -> NSMenuItem {
        row(action.title, symbol: symbol, tint: tint, combo: hotkey(action)) { [weak self] in
            self?.coordinator.perform(action)
        }
    }

    enum Tint {
        case record
    }

    private func row(_ title: String, symbol: String?, tint: Tint? = nil, combo: KeyCombo? = nil, perform: @escaping () -> Void) -> NSMenuItem {
        let item = MenuActionItem(title: title, perform: perform)
        if let symbol {
            item.image = Self.icon(symbol, tint: tint)
        }
        if let (key, modifiers) = combo?.menuKeyEquivalent {
            item.keyEquivalent = key
            item.keyEquivalentModifierMask = modifiers
        }
        return item
    }

    private static var icons: [String: NSImage] = [:]

    private static func icon(_ symbol: String, tint: Tint?) -> NSImage? {
        let key = tint == nil ? symbol : "\(symbol) record \(NSApp.effectiveAppearance.name.rawValue)"
        if let cached = icons[key] {
            return cached
        }
        let image = makeIcon(symbol, tint: tint)
        icons[key] = image
        return image
    }

    private static func makeIcon(_ symbol: String, tint: Tint?) -> NSImage? {
        var configuration = NSImage.SymbolConfiguration(pointSize: 13, weight: .regular)
        if tint == .record {
            configuration = configuration.applying(.init(paletteColors: [NSColor(Theme.record)]))
        }
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?.withSymbolConfiguration(configuration)
        image?.isTemplate = tint == nil
        return image
    }
}

private final class MenuActionItem: NSMenuItem {
    private let perform: () -> Void

    init(title: String, perform: @escaping () -> Void) {
        self.perform = perform
        super.init(title: title, action: #selector(run), keyEquivalent: "")
        target = self
    }

    @available(*, unavailable)
    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func run() {
        perform()
    }
}

extension KeyCombo {
    private static let specialKeys: [KeyCode: Int] = [
        .space: 0x20, .returnKey: 0x0D, .tab: 0x09, .escape: 0x1B, .delete: 0x08, .forwardDelete: NSDeleteFunctionKey,
        .leftArrow: NSLeftArrowFunctionKey, .rightArrow: NSRightArrowFunctionKey, .downArrow: NSDownArrowFunctionKey, .upArrow: NSUpArrowFunctionKey,
        .home: NSHomeFunctionKey, .end: NSEndFunctionKey, .pageUp: NSPageUpFunctionKey, .pageDown: NSPageDownFunctionKey,
    ]

    var menuKeyEquivalent: (String, NSEvent.ModifierFlags)? {
        let key: String
        if let special = self.key.flatMap({ Self.specialKeys[$0] }), let scalar = UnicodeScalar(special) {
            key = String(Character(scalar))
        } else if keyLabel.count == 1 {
            key = keyLabel.lowercased()
        } else {
            return nil
        }
        let flags = eventFlags
        var modifiers: NSEvent.ModifierFlags = []
        if flags.contains(.maskCommand) { modifiers.insert(.command) }
        if flags.contains(.maskShift) { modifiers.insert(.shift) }
        if flags.contains(.maskAlternate) { modifiers.insert(.option) }
        if flags.contains(.maskControl) { modifiers.insert(.control) }
        return (key, modifiers)
    }
}
