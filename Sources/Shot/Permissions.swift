import AppKit
import ApplicationServices
import CoreGraphics
import ShotCore

@MainActor
enum Permissions {
    static var hasScreenCapture: Bool { CGPreflightScreenCaptureAccess() }

    private(set) static var requestedScreenCapture = false

    static func requestScreenCapture(keepsExistingGrant: Bool = false) {
        requestedScreenCapture = true
        Task {
            if !keepsExistingGrant {
                await quitPromptHelperThatMayRememberAnEarlierBundleID()
                await clearStaleGrantFromADifferentlySignedBuild()
            }
            CGRequestScreenCaptureAccess()
        }
    }

    private nonisolated static func clearStaleGrantFromADifferentlySignedBuild() async {
        let bundleID = Bundle.main.bundleIdentifier ?? "com.lorcanwashere.Shot"
        await run("/usr/bin/tccutil", ["reset", "ScreenCapture", bundleID])
    }

    private nonisolated static func quitPromptHelperThatMayRememberAnEarlierBundleID() async {
        await run("/usr/bin/killall", ["universalAccessAuthWarn"])
    }

    private nonisolated static func run(_ tool: String, _ arguments: [String]) async {
        await withCheckedContinuation { (finished: CheckedContinuation<Void, Never>) in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: tool)
            process.arguments = arguments
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            process.terminationHandler = { _ in finished.resume() }
            do {
                try process.run()
            } catch {
                finished.resume()
            }
        }
    }

    static var hasAccessibility: Bool { AXIsProcessTrusted() }

    static func requestAccessibility() {
        let key = "AXTrustedCheckOptionPrompt" as CFString
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    static func openAccessibilitySettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }

    static func openSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
    }

    static func relaunch() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = ["-n", Bundle.main.bundlePath]
        do {
            try process.run()
            NSApp.terminate(nil)
        } catch {
            Toast.error("Couldn't relaunch Shot. Quit and open it again.")
        }
    }

    private static let systemSettingsPrivacyPane = "com.apple.settings.PrivacySecurity.extension"
    private static let systemSettingsReopenDelay = Duration.seconds(3)
    private static let marginAfterSystemSettings = Duration.seconds(1)

    static func isQuitFromSystemSettings(_ event: NSAppleEventDescriptor?) -> Bool {
        guard let event, event.eventClass == kCoreEventClass, event.eventID == kAEQuitApplication,
              let sender = event.attributeDescriptor(forKeyword: keySenderPIDAttr)?.int32Value
        else {
            return false
        }
        return NSRunningApplication(processIdentifier: sender)?.bundleIdentifier == systemSettingsPrivacyPane
    }

    static func reopenUnlessSystemSettingsDoes() {
        guard let executable = Bundle.main.executableURL else {
            return
        }
        let helper = ReopenHelper(
            app: Bundle.main.bundleURL,
            processName: executable.lastPathComponent,
            delay: systemSettingsReopenDelay + marginAfterSystemSettings
        )
        try? helper.start()
    }
}
