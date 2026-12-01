import AppKit
import os
import ShotCore

private let log = Logger.shot("system-shortcuts")

@MainActor
enum SystemShortcuts {
    private static var hotkeys: [String: Any] {
        UserDefaults(suiteName: SystemScreenshotShortcut.domain)?.dictionary(forKey: SystemScreenshotShortcut.key) ?? [:]
    }

    static var macOSOwnsKeys: Bool { SystemScreenshotShortcut.anyEnabled(in: hotkeys) }

    static func useShot(_ on: Bool) {
        let store = UserDefaults.standard
        store.set(on, forKey: PreferenceKey.replacesSystemScreenshots)
        Preferences.registerDefaults()
        HotkeyCenter.shared.reloadFromPreferences(force: true)
        if on, macOSOwnsKeys {
            store.set(setMacOSShortcuts(enabled: false), forKey: PreferenceKey.disabledSystemScreenshots)
        } else if !on, Preferences().disabledSystemScreenshots {
            if setMacOSShortcuts(enabled: true) {
                store.set(false, forKey: PreferenceKey.disabledSystemScreenshots)
            }
        }
    }

    static func openKeyboardSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension")!)
    }

    static func takeKeys() {
        let prefs = Preferences()
        guard prefs.replacesSystemScreenshots else {
            return
        }
        useShot(!(prefs.disabledSystemScreenshots && macOSOwnsKeys))
    }

    static func giveBackKeys() {
        let prefs = Preferences()
        guard prefs.replacesSystemScreenshots, prefs.disabledSystemScreenshots else {
            return
        }
        if macOSOwnsKeys {
            useShot(false)
        } else if setMacOSShortcuts(enabled: true) {
            UserDefaults.standard.set(false, forKey: PreferenceKey.disabledSystemScreenshots)
        }
    }

    static func giveBackTextCaptureKeyIfNeeded() {
        let store = UserDefaults.standard
        Preferences.removeTextCapture(in: store)
        Preferences.removeTranslateTarget(in: store)
        Preferences.removeRememberedPanels(in: store)
        Preferences.migrateCaptureActions(in: store)
        Preferences.removeMenuOnlyHotkeys(in: store)
        let prefs = Preferences()
        guard !prefs.gaveBackTextCaptureKey else {
            return
        }
        if prefs.disabledSystemScreenshots, let updated = SystemScreenshotShortcut.givingBackTextCaptureKey(in: hotkeys) {
            apply(updated, wait: false)
            guard SystemScreenshotShortcut.givingBackTextCaptureKey(in: hotkeys) == nil else {
                log.error("macOS did not turn ⇧⌘6 back on")
                return
            }
        }
        store.set(true, forKey: PreferenceKey.gaveBackTextCaptureKey)
    }

    static func giveBackFullScreenKeyIfNeeded() {
        let prefs = Preferences()
        guard !prefs.gaveBackFullScreenKey else {
            return
        }
        if prefs.disabledSystemScreenshots, let updated = SystemScreenshotShortcut.givingBackFullScreenKey(in: hotkeys) {
            apply(updated, wait: false)
            guard SystemScreenshotShortcut.givingBackFullScreenKey(in: hotkeys) == nil else {
                log.error("macOS did not turn ⇧⌘3 back on")
                return
            }
        }
        UserDefaults.standard.set(true, forKey: PreferenceKey.gaveBackFullScreenKey)
    }

    private static func setMacOSShortcuts(enabled: Bool) -> Bool {
        guard apply(SystemScreenshotShortcut.setting(enabled: enabled, in: hotkeys), wait: enabled) else {
            return false
        }
        let applied = macOSOwnsKeys == enabled
        if !applied {
            log.error("macOS screenshot shortcuts did not turn \(enabled ? "on" : "off", privacy: .public)")
            Toast.error("Couldn't change the macOS screenshot shortcuts. Change them in Keyboard Shortcuts.")
        }
        return applied
    }

    @discardableResult
    private static func apply(_ hotkeys: [String: Any], wait: Bool) -> Bool {
        guard let domain = UserDefaults(suiteName: SystemScreenshotShortcut.domain) else {
            return false
        }
        domain.set(hotkeys, forKey: SystemScreenshotShortcut.key)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings")
        process.arguments = ["-u"]
        process.terminationHandler = { process in
            if process.terminationStatus != 0 {
                log.error("activateSettings exited with status \(process.terminationStatus, privacy: .public)")
            }
        }
        do {
            try process.run()
            if wait {
                process.waitUntilExit()
            }
        } catch {
            log.error("activateSettings failed: \(error.localizedDescription, privacy: .public)")
        }
        return true
    }
}
