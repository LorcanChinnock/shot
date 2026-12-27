import AppKit
import os
import ShotCore

private let log = Logger.shot("app")

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let state = AppState()
    lazy var coordinator = CaptureCoordinator(state: state)
    private var defaultsObserver: NSObjectProtocol?
    private var statusMenu: StatusMenu?
    private var systemSettingsAskedToQuit = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        Bundle.main.bundleIdentifier.flatMap(EarlierBundleID.init(replacedBy:))?.carryOver()
        let saved = Bundle.main.bundleIdentifier.flatMap(UserDefaults.standard.persistentDomain(forName:)) ?? [:]
        WelcomeWindow.loadProgress()
        Preferences.keepEarlierSelectionAids(saved: saved)
        Preferences.registerDefaults()
        StickerArt.library = StickerLibrary.app
        applyAppearance()
        SystemShortcuts.giveBackTextCaptureKeyIfNeeded()
        SystemShortcuts.giveBackFullScreenKeyIfNeeded()
        HotkeyCenter.shared.onPress = { [weak self] action in
            self?.coordinator.perform(action)
        }
        HotkeyCenter.shared.reloadFromPreferences()
        if let launch = Perf.millisecondsSinceLaunch() {
            Perf.signposter.emitEvent("Ready", "launch ms=\(launch)")
        }
        Perf.watchMenuOpening()
        QuickAccessController.shared.onAnnotate = { [weak self] url in
            self?.coordinator.annotate(url)
        }
        QuickAccessController.shared.onExportGIF = { [weak self] url in
            self?.coordinator.exportGIF(url)
        }
        GalleryController.shared.onEdit = { [weak self] url in
            self?.coordinator.annotate(url)
        }
        GalleryController.shared.onExportGIF = { [weak self] url in
            self?.coordinator.exportGIF(url)
        }
        GalleryController.shared.onScreenshot = { [weak self] in
            self?.coordinator.perform(.screenshot)
        }
        defaultsObserver = NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                HotkeyCenter.shared.reloadFromPreferences()
                self?.applyAppearance()
            }
        }
        installEditMenu()
        _ = Updater.shared
        statusMenu = StatusMenu(state: state, coordinator: coordinator)
        Task.detached(priority: .utility) {
            ColorSampler.killUncancellableSystemLoupe()
            await Recorder.recoverLeftoverSegments()
            let swept = TemporaryCaptures.sweep()
            if swept > 0 {
                log.notice("Swept \(swept) old captures taken with saving off")
            }
            let pruned = ProjectStore.app.prune()
            if pruned > 0 {
                log.notice("Pruned \(pruned) projects whose files are gone")
            }
            let takes = VoiceoverTakes.removeUnused(in: VoiceoverRecorder.folder, projects: ProjectStore.app)
            if takes > 0 {
                log.notice("Removed \(takes) voiceover takes no project uses")
            }
        }
        WelcomeWindow.showIfNeeded()
        if Permissions.hasScreenCapture, WelcomeWindow.progress == .done {
            SystemShortcuts.takeKeys()
        }
        log.notice("Shot launched")
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        systemSettingsAskedToQuit = Permissions.isQuitFromSystemSettings(NSAppleEventManager.shared().currentAppleEvent)
        let recording = coordinator.isRecording
        guard recording || EditorWindowController.hasUnsavedChanges || VideoEditorWindowController.hasUnsavedChanges else {
            return .terminateNow
        }
        Task {
            if recording {
                log.notice("Quitting while recording; saving the recording first")
                await coordinator.finishRecording(within: .seconds(10))
            }
            var proceed = await EditorWindowController.confirmQuit()
            if proceed {
                proceed = await VideoEditorWindowController.confirmQuit()
            }
            if !proceed {
                log.notice("Quit cancelled from an editor's unsaved changes")
            }
            NSApp.reply(toApplicationShouldTerminate: proceed)
        }
        return .terminateLater
    }

    func applicationWillTerminate(_ notification: Notification) {
        Toast.commitPending()
        TextIndexer.shared.stop()
        if ColorSampler.isSystemLoupeShowing {
            ColorSampler.killUncancellableSystemLoupe()
        }
        SystemShortcuts.giveBackKeys()
        if systemSettingsAskedToQuit {
            log.notice("Quit from System Settings; reopening Shot if macOS doesn't")
            Permissions.reopenUnlessSystemSettingsDoes()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if GlassWindow.showMostRecent() {
            log.notice("Reopened; showing the window used last")
            return false
        }
        log.notice("Reopened; showing Settings")
        MainWindowController.showSettings()
        return false
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            handle(url)
        }
    }

    private func handle(_ url: URL) {
        guard let scheme = url.scheme, ShotURL.schemes.contains(scheme) else {
            return
        }
        log.notice("URL received: \(url.absoluteString)")
        let route: ShotURL
        do {
            route = try ShotURL(url)
        } catch ShotURL.ParseError.notShot {
            return
        } catch {
            Toast.error(error.localizedDescription)
            return
        }
        switch route {
        case .pause:
            coordinator.togglePause()
        case .gallery:
            MainWindowController.showLibrary()
        case let .settings(name):
            let section = name.flatMap(SettingsSection.init(rawValue:))
            if let name, section == nil {
                Toast.error("Unknown settings section: \(name)")
                return
            }
            MainWindowController.showSettings(section: section)
        case .welcome:
            WelcomeWindow.showAgain()
        case let .captureTimer(seconds):
            coordinator.captureAfterCountdown(seconds: seconds)
        case let .edit(route):
            coordinator.edit(route)
        case let .action(action, target):
            coordinator.perform(action, target: target)
        }
    }

    private func applyAppearance() {
        let appearance: NSAppearance? = switch Preferences().appearance {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
        if NSApp.appearance != appearance {
            NSApp.appearance = appearance
        }
    }

    private func installEditMenu() {
        let app = NSMenu(title: "Shot")
        app.addItem(withTitle: String(localized: "Settings…"), action: #selector(showSettings), keyEquivalent: ",").target = self
        app.addItem(.separator())
        app.addItem(withTitle: String(localized: "Close All Windows"), action: #selector(closeAllWindows), keyEquivalent: "q").target = self
        app.addItem(withTitle: String(localized: "Quit Shot"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        let appItem = NSMenuItem(title: "Shot", action: nil, keyEquivalent: "")
        appItem.submenu = app

        let file = NSMenu(title: String(localized: "File"))
        file.addItem(withTitle: String(localized: "Close Window"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        let fileItem = NSMenuItem(title: String(localized: "File"), action: nil, keyEquivalent: "")
        fileItem.submenu = file

        let edit = NSMenu(title: String(localized: "Edit"))
        edit.addItem(withTitle: String(localized: "Undo"), action: Selector(("undo:")), keyEquivalent: "z")
        let redo = edit.addItem(withTitle: String(localized: "Redo"), action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(.separator())
        edit.addItem(withTitle: String(localized: "Cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: String(localized: "Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: String(localized: "Paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: String(localized: "Select All"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        edit.addItem(.separator())
        let arrange = NSMenu(title: EditorMenuCommand.arrange.title)
        let moves: [(LayerMove, Selector, String, NSEvent.ModifierFlags)] = [
            (.toFront, #selector(EditorWindowController.bringToFront(_:)), "]", [.command, .option]),
            (.forward, #selector(EditorWindowController.bringForward(_:)), "]", .command),
            (.backward, #selector(EditorWindowController.sendBackward(_:)), "[", .command),
            (.toBack, #selector(EditorWindowController.sendToBack(_:)), "[", [.command, .option]),
        ]
        for (move, action, key, modifiers) in moves {
            arrange.addItem(withTitle: EditorMenuCommand.move(move).title, action: action, keyEquivalent: key).keyEquivalentModifierMask = modifiers
        }
        edit.addItem(withTitle: EditorMenuCommand.arrange.title, action: nil, keyEquivalent: "").submenu = arrange
        edit.addItem(.separator())
        edit.addItem(withTitle: String(localized: "Copy Style"), action: #selector(EditorWindowController.copyStyle(_:)), keyEquivalent: "c").keyEquivalentModifierMask = [.command, .option]
        edit.addItem(withTitle: String(localized: "Paste Style"), action: #selector(EditorWindowController.pasteStyle(_:)), keyEquivalent: "v").keyEquivalentModifierMask = [.command, .option]
        edit.addItem(withTitle: String(localized: "Reset Style"), action: #selector(EditorWindowController.resetStyle(_:)), keyEquivalent: "")
        edit.addItem(withTitle: String(localized: "Apply Style to All Images"), action: #selector(EditorWindowController.applyStyleToAllImages(_:)), keyEquivalent: "")
        edit.addItem(withTitle: String(localized: "Trim Idle Time"), action: #selector(VideoEditorWindowController.trimIdleTime(_:)), keyEquivalent: "")
        edit.addItem(withTitle: String(localized: "Flatten"), action: #selector(EditorWindowController.flatten(_:)), keyEquivalent: "")
        edit.addItem(withTitle: String(localized: "Revert to Original"), action: #selector(EditorWindowController.revertToOriginal(_:)), keyEquivalent: "")
        let editItem = NSMenuItem(title: String(localized: "Edit"), action: nil, keyEquivalent: "")
        editItem.submenu = edit
        let main = NSMenu()
        main.addItem(appItem)
        main.addItem(fileItem)
        main.addItem(editItem)
        NSApp.mainMenu = main
    }

    @objc private func showSettings() {
        MainWindowController.showSettings()
    }

    @objc private func closeAllWindows() {
        GlassWindow.closeAll()
    }
}
