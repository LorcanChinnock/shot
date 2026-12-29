import AppKit
import Observation
import os
import ShotCore
import Sparkle

private let log = Logger.shot("update")

@MainActor
@Observable
final class Updater: NSObject {
    static let shared = Updater()

    private(set) var pendingVersion: String?
    private(set) var canCheckForUpdates = false
    private(set) var lastCheckResult: UpdateCheckResult?
    let isEnabled: Bool

    @ObservationIgnored private var updater: SPUUpdater!
    @ObservationIgnored private var driver: UpdateUserDriver!
    @ObservationIgnored private var canCheckObservation: NSKeyValueObservation?

    private override init() {
        let feed = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String
        isEnabled = !(feed ?? "").isEmpty
        super.init()
        driver = UpdateUserDriver(owner: self, standardDelegate: self)
        updater = SPUUpdater(hostBundle: .main, applicationBundle: .main, userDriver: driver, delegate: self)
        driver.updater = updater
        canCheckObservation = updater.observe(\.canCheckForUpdates, options: [.initial, .new]) { [weak self] _, _ in
            MainActor.assumeIsolated {
                guard let self else {
                    return
                }
                self.canCheckForUpdates = self.updater.canCheckForUpdates
            }
        }
        if isEnabled {
            start()
        }
    }

    private func start() {
        do {
            try updater.start()
        } catch {
            log.error("The updater didn't start: \(error.localizedDescription, privacy: .public)")
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1))
                let alert = NSAlert()
                alert.messageText = String(localized: "Shot can’t check for updates")
                alert.informativeText = String(localized: "The updater didn’t start. Install the latest Shot from the website to get updates again.")
                alert.runModal()
            }
        }
    }

    var automaticallyChecks: Bool {
        get {
            access(keyPath: \.automaticallyChecks)
            return updater.automaticallyChecksForUpdates
        }
        set {
            withMutation(keyPath: \.automaticallyChecks) {
                updater.automaticallyChecksForUpdates = newValue
            }
            log.notice("Automatic update checks \(newValue ? "on" : "off")")
        }
    }

    var status: UpdateStatus {
        UpdateStatus(hasFeed: isEnabled, pendingVersion: pendingVersion, lastResult: lastCheckResult, lastCheck: isEnabled ? updater.lastUpdateCheckDate : nil)
    }

    func checkForUpdates() {
        NSApp.activate()
        updater.checkForUpdates()
    }

    func updateShown(version: String, userInitiated: Bool) {
        if !userInitiated {
            pendingVersion = version
        }
    }

    func updateGotAttention() {
        pendingVersion = nil
    }

    func updateSessionEnded() {
        pendingVersion = nil
    }
}

extension Updater: SPUUpdaterDelegate {
    nonisolated func updaterShouldPromptForPermissionToCheck(forUpdates updater: SPUUpdater) -> Bool {
        MainActor.assumeIsolated { !WelcomeWindow.isOpen }
    }

    nonisolated func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        let version = item.displayVersionString
        Task { @MainActor in
            lastCheckResult = .found(version: version)
        }
    }

    nonisolated func updaterDidNotFindUpdate(_ updater: SPUUpdater) {
        Task { @MainActor in
            lastCheckResult = .upToDate
        }
    }

    nonisolated func updater(_ updater: SPUUpdater, shouldProceedWithUpdate updateItem: SUAppcastItem, updateCheck: SPUUpdateCheck) throws {
        let running = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        let infoURL = Bundle.main.bundleURL.appending(path: "Contents/Info.plist")
        guard let installed = NSDictionary(contentsOf: infoURL)?["CFBundleShortVersionString"] as? String, installed != running else {
            return
        }
        log.notice("Shot \(installed) is installed but \(running ?? "?") is running; offering a relaunch")
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                Self.offerRelaunch(installed: installed)
            }
        }
        throw NSError(domain: SUSparkleErrorDomain, code: Int(SUError.installationCanceledError.rawValue))
    }

    private static func offerRelaunch(installed: String) {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = String(localized: "Shot \(installed) is installed")
        alert.informativeText = String(localized: "It was installed while Shot was running. Relaunch to use it.")
        alert.addButton(withTitle: String(localized: "Relaunch"))
        alert.addButton(withTitle: String(localized: "Later"))
        if alert.runModal() == .alertFirstButtonReturn {
            Permissions.relaunch()
        }
    }
}

extension Updater: SPUStandardUserDriverDelegate {}
