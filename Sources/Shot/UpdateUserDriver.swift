import AppKit
import os
import ShotCore
import Sparkle

private let log = Logger.shot("update")

@MainActor
final class UpdateUserDriver: NSObject, SPUUserDriver {
    private let standard: SPUStandardUserDriver
    private weak var owner: Updater?
    weak var updater: SPUUpdater?

    private let model = UpdatePromptModel()
    private var window: UpdatePromptWindow?
    private var item: SUAppcastItem?

    private var choiceReply: ((SPUUserUpdateChoice) -> Void)?
    private var cancellation: (() -> Void)?
    private var installReply: ((SPUUserUpdateChoice) -> Void)?
    private var retryTermination: (() -> Void)?
    private var choseInstall = false
    private var receivedAttention = false
    private var opportuneTime = ContinuousClock.now
    private var observers: [NSObjectProtocol] = []

    init(owner: Updater, standardDelegate: SPUStandardUserDriverDelegate) {
        self.owner = owner
        standard = SPUStandardUserDriver(hostBundle: .main, delegate: standardDelegate)
        super.init()
        model.actions = UpdatePromptModel.Actions(
            install: { [weak self] in self?.install() },
            later: { [weak self] in self?.choose(.dismiss) },
            skip: { [weak self] in self?.choose(.skip) },
            cancel: { [weak self] in self?.cancel() },
            relaunch: { [weak self] in self?.relaunch() },
            setInstallsAutomatically: { [weak self] on in self?.updater?.automaticallyDownloadsUpdates = on }
        )
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.noteAttention() }
        })
        observers.append(center.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.noteAttention() }
        })
    }

    func show(_ request: SPUUpdatePermissionRequest, reply: @escaping (SUUpdatePermissionResponse) -> Void) {
        standard.show(request, reply: reply)
    }

    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) {
        self.cancellation = cancellation
        model.offer = nil
        model.buttons = nil
        model.canCancel = true
        model.phase = .checking
        promptWindow().present(activating: true)
    }

    func showUpdateFound(with appcastItem: SUAppcastItem, state: SPUUserUpdateState, reply: @escaping (SPUUserUpdateChoice) -> Void) {
        item = appcastItem
        choiceReply = reply
        cancellation = nil
        choseInstall = false
        receivedAttention = false
        let offer = Self.offer(appcastItem, state: state)
        model.offer = offer
        model.buttons = UpdatePromptButtons(
            offer: offer,
            automaticallyChecks: updater?.automaticallyChecksForUpdates ?? false,
            allowsAutomaticUpdates: updater?.allowsAutomaticUpdates ?? false
        )
        model.installsAutomatically = updater?.automaticallyDownloadsUpdates ?? false
        model.phase = .offer
        log.notice("Update \(appcastItem.displayVersionString) available")
        owner?.updateShown(version: appcastItem.displayVersionString, userInitiated: state.userInitiated)
        if state.userInitiated {
            promptWindow().present(activating: true)
        } else {
            showScheduled()
        }
    }

    func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {
        guard model.offer?.highlights.isEmpty == true else {
            return
        }
        let encoding = downloadData.textEncodingName
            .map { CFStringConvertIANACharSetNameToEncoding($0 as CFString) }
            .flatMap { $0 == kCFStringEncodingInvalidId ? nil : String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding($0)) } ?? .utf8
        guard let notes = String(data: downloadData.data, encoding: encoding) else {
            return
        }
        let format = ReleaseHighlights.format(mimeType: downloadData.mimeType, pathExtension: downloadData.url.pathExtension)
        model.offer?.highlights = ReleaseHighlights.parse(notes, format: format)
    }

    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: any Error) {
        log.error("Release notes didn't download: \(error.localizedDescription, privacy: .public)")
    }

    func showUpdateNotFoundWithError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        closeWindow()
        standard.showUpdateNotFoundWithError(error, acknowledgement: acknowledgement)
    }

    func showUpdaterError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        closeWindow()
        standard.showUpdaterError(error, acknowledgement: acknowledgement)
    }

    func showDownloadInitiated(cancellation: @escaping () -> Void) {
        self.cancellation = cancellation
        model.download = UpdateDownloadProgress()
        model.canCancel = true
        model.phase = .downloading
        showIfHidden()
    }

    func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) {
        model.download.expect(expectedContentLength)
    }

    func showDownloadDidReceiveData(ofLength length: UInt64) {
        model.download.receive(length)
    }

    func showDownloadDidStartExtractingUpdate() {
        cancellation = nil
        model.canCancel = false
        model.phase = .preparing(0)
        showIfHidden()
    }

    func showExtractionReceivedProgress(_ progress: Double) {
        model.phase = .preparing(progress)
    }

    func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) {
        if choseInstall {
            log.notice("Update ready; installing and relaunching as chosen")
            model.phase = .installing
            reply(.install)
            return
        }
        installReply = reply
        model.phase = .ready
        promptWindow().present(activating: false)
        NSApp.requestUserAttention(.informationalRequest)
    }

    func showInstallingUpdate(withApplicationTerminated applicationTerminated: Bool, retryTerminatingApplication: @escaping () -> Void) {
        if applicationTerminated {
            model.phase = .installing
            return
        }
        retryTermination = retryTerminatingApplication
        closeWindow()
    }

    func showUpdateInstalledAndRelaunched(_ relaunched: Bool, acknowledgement: @escaping () -> Void) {
        closeWindow()
        standard.showUpdateInstalledAndRelaunched(relaunched, acknowledgement: acknowledgement)
    }

    func showUpdateInFocus() {
        if let window, window.isVisible {
            window.present(activating: true)
        } else if retryTermination != nil {
            model.phase = .ready
            promptWindow().present(activating: true)
        } else {
            standard.showUpdateInFocus()
        }
    }

    func dismissUpdateInstallation() {
        choiceReply = nil
        cancellation = nil
        installReply = nil
        retryTermination = nil
        choseInstall = false
        receivedAttention = false
        item = nil
        closeWindow()
        standard.dismissUpdateInstallation()
        owner?.updateSessionEnded()
    }

    @objc func resetTimeSinceOpportuneUpdateNotice() {
        opportuneTime = .now
    }

    @objc func logGentleScheduledUpdateReminderWarningIfNeeded() {}

    private func showScheduled() {
        let nearLaunch = ContinuousClock.now - opportuneTime <= .seconds(3)
        promptWindow().present(activating: nearLaunch)
    }

    private func noteAttention() {
        guard !receivedAttention, model.phase == .offer, let window, window.isKeyWindow, NSApp.isActive else {
            return
        }
        receivedAttention = true
        owner?.updateGotAttention()
    }

    private func install() {
        guard let offer = model.offer else {
            return
        }
        if offer.isInformationOnly {
            if let url = item?.infoURL {
                NSWorkspace.shared.open(url)
            }
            choose(.dismiss)
            return
        }
        choseInstall = true
        switch offer.stage {
        case .notDownloaded:
            model.download = UpdateDownloadProgress()
            model.canCancel = false
            model.phase = .downloading
        case .downloaded:
            model.canCancel = false
            model.phase = .preparing(0)
        case .installing:
            model.phase = .installing
        }
        reply(.install)
    }

    private func choose(_ choice: SPUUserUpdateChoice) {
        reply(choice)
        closeWindow()
    }

    private func reply(_ choice: SPUUserUpdateChoice) {
        if !receivedAttention {
            receivedAttention = true
            owner?.updateGotAttention()
        }
        let reply = choiceReply
        choiceReply = nil
        reply?(choice)
    }

    private func cancel() {
        let cancellation = cancellation
        self.cancellation = nil
        cancellation?()
        closeWindow()
    }

    private func relaunch() {
        model.phase = .installing
        if let installReply {
            self.installReply = nil
            installReply(.install)
        } else if let retryTermination {
            retryTermination()
        }
    }

    private func promptWindow() -> UpdatePromptWindow {
        if let window {
            return window
        }
        let window = UpdatePromptWindow(model: model)
        self.window = window
        return window
    }

    private func showIfHidden() {
        if window?.isVisible != true {
            promptWindow().present(activating: false)
        }
    }

    private func closeWindow() {
        window?.orderOut(nil)
        window = nil
    }

    private static func offer(_ item: SUAppcastItem, state: SPUUserUpdateState) -> UpdateOffer {
        let info = Bundle.main.infoDictionary ?? [:]
        let stage: UpdateOffer.Stage = switch state.stage {
        case .downloaded: .downloaded
        case .installing: .installing
        default: .notDownloaded
        }
        var highlights: [String] = []
        if let notes = item.itemDescription {
            let format: ReleaseHighlights.Format = switch item.itemDescriptionFormat {
            case "markdown": .markdown
            case "plain-text": .plainText
            default: .html
            }
            highlights = ReleaseHighlights.parse(notes, format: format)
        }
        return UpdateOffer(
            version: item.displayVersionString,
            build: item.versionString,
            installedVersion: info["CFBundleShortVersionString"] as? String ?? "?",
            installedBuild: info["CFBundleVersion"] as? String ?? "?",
            stage: stage,
            isCritical: item.isCriticalUpdate,
            isMajorUpgrade: item.isMajorUpgrade,
            isInformationOnly: item.isInformationOnlyUpdate,
            highlights: highlights
        )
    }
}
