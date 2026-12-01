import AppKit
import AVFoundation
import os
import Observation
import ShotCore
import SwiftUI

private let log = Logger.shot("quick-access")

struct QuickAccessCard: Identifiable {
    static let width = QuickAccessLayout.cardWidth

    let id = UUID()
    let fileURL: URL
    var thumbnail: NSImage
    let isVideo: Bool
    var styledURL: URL?
    var duration: Double?
    var confirmation: ActionConfirmation?
    var isLifted = false
    var wasDropped = false

    var height: CGFloat { QuickAccessLayout.cardHeight(for: thumbnail.size) }
}

@MainActor
@Observable
final class QuickAccessModel {
    var cards: [QuickAccessCard] = []
    var isFannedOut = false

    var layout: QuickAccessLayout { QuickAccessLayout(cardHeights: cards.map(\.height), fannedOut: isFannedOut) }
}

struct QuickAccessCardAction {
    let title: String
    var children: [QuickAccessCardAction] = []
    let perform: () -> Void
}

@MainActor
final class QuickAccessController {
    static let shared = QuickAccessController()
    static let maxCards = 5
    static let inset = QuickAccessLayout.screenInset

    var onAnnotate: ((URL) -> Void)?
    var onExportGIF: ((URL) -> Void)?

    private let model = QuickAccessModel()
    private var panel: FloatingPanelWindow?
    private var timers: [UUID: Task<Void, Never>] = [:]
    private var settleTask: Task<Void, Never>?
    private var shadowTask: Task<Void, Never>?
    private lazy var drag = QuickAccessDrag(controller: self)
    private var voiceOverFocus: Set<UUID> = []
    private var pointerMonitors: [Any] = []

    private static let exitDuration: Duration = .seconds(QuickAccessLayout.exitDuration)

    func add(fileURL: URL, thumbnail: CGImage, size: NSSize, copied: Bool) {
        add(QuickAccessCard(fileURL: fileURL, thumbnail: NSImage(cgImage: thumbnail, size: size), isVideo: false), copied: copied)
    }

    func setStyled(_ png: Data, thumbnail: CGImage, size: NSSize, of fileURL: URL) async {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("Styled captures/\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent(fileURL.deletingPathExtension().lastPathComponent)
            .appendingPathExtension("png")
        let written = await Task.detached {
            do {
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try png.write(to: url, options: .atomic)
                return true
            } catch {
                log.error("Could not write the styled capture: \(error.localizedDescription, privacy: .public)")
                return false
            }
        }.value
        guard written else {
            return
        }
        guard let index = model.cards.firstIndex(where: { $0.fileURL == fileURL && !$0.isVideo }) else {
            Self.removeStyled(url)
            return
        }
        model.cards[index].thumbnail = NSImage(cgImage: thumbnail, size: size)
        model.cards[index].styledURL = url
        layout()
    }

    private static func removeStyled(_ url: URL) {
        try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
    }

    private static let droppedStyledLifetime: Duration = .seconds(600)

    private static func removeStyled(_ url: URL, after delay: Duration) {
        Task {
            try? await Task.sleep(for: delay)
            removeStyled(url)
        }
    }

    func add(videoURL: URL, thumbnail: CGImage?, copied: Bool) {
        let image = thumbnail.map { NSImage(cgImage: $0, size: .zero) } ?? NSImage(systemSymbolName: "film", accessibilityDescription: nil) ?? NSImage()
        let card = QuickAccessCard(fileURL: videoURL, thumbnail: image, isVideo: true)
        add(card, copied: copied)
        Task { @MainActor [weak self] in
            guard let seconds = try? await AVURLAsset(url: videoURL).load(.duration).seconds, seconds.isFinite,
                  let self, let index = self.model.cards.firstIndex(where: { $0.id == card.id }) else {
                return
            }
            self.model.cards[index].duration = seconds
        }
    }

    private func afterSwiftUIRendersTheState(_ work: @escaping @MainActor () async -> Void) {
        Task { @MainActor in
            await work()
        }
    }

    private func add(_ card: QuickAccessCard, copied: Bool) {
        let opening = Perf.begin("Quick Access open")
        settleTask?.cancel()
        ensurePanel()
        layout(for: model.cards + [card], growOnly: true)
        panel?.orderFrontRegardless()
        afterSwiftUIRendersTheState { [weak self] in
            guard let self else {
                return
            }
            withAnimation(Motion.arrive) {
                self.model.cards.append(card)
            }
            self.followShadow()
            Perf.endAtCommit("Quick Access open", opening, "card")
            while self.model.cards.count > Self.maxCards {
                self.remove(self.model.cards[0].id)
            }
            self.startTimer(for: card.id)
            self.settle()
            if copied {
                try? await Task.sleep(for: .seconds(Moment.panelArrive.duration))
                self.confirm("Copied", on: card.id)
            }
        }
        announce(card)
    }

    private func announce(_ card: QuickAccessCard) {
        guard let panel else {
            return
        }
        let message = card.isVideo ? String(localized: "Recording ready in Quick Access") : String(localized: "Screenshot ready in Quick Access")
        NSAccessibility.post(element: panel, notification: .announcementRequested, userInfo: [
            .announcement: message,
            .priority: NSAccessibilityPriorityLevel.medium.rawValue,
        ])
    }

    func remove(_ id: UUID) {
        timers.removeValue(forKey: id)?.cancel()
        voiceOverFocus.remove(id)
        if let card = model.cards.first(where: { $0.id == id }), let styled = card.styledURL {
            if card.wasDropped {
                Self.removeStyled(styled, after: Self.droppedStyledLifetime)
            } else {
                Self.removeStyled(styled)
            }
        }
        withAnimation(Motion.leave) {
            model.cards.removeAll { $0.id == id }
        }
        followShadow()
        if model.cards.isEmpty {
            fold()
        }
        settle()
    }

    private func settle() {
        settleTask?.cancel()
        settleTask = Task { [weak self] in
            try? await Task.sleep(for: Self.exitDuration)
            guard !Task.isCancelled, let self else {
                return
            }
            if self.model.cards.isEmpty {
                self.panel?.orderOut(nil)
            } else {
                self.layout()
                self.panel?.refreshShadow()
            }
        }
    }

    private func followShadow() {
        shadowTask?.cancel()
        shadowTask = Task { [weak self] in
            let end = ContinuousClock.now + Self.exitDuration
            while !Task.isCancelled, ContinuousClock.now < end {
                self?.panel?.invalidateShadow()
                try? await Task.sleep(for: .milliseconds(16))
            }
        }
    }

    func setHovering(_ hovering: Bool, card id: UUID) {
        if hovering {
            if let index = model.cards.firstIndex(where: { $0.id == id }), model.cards[index].confirmation != nil {
                model.cards[index].confirmation = nil
            }
            fanOut()
        } else {
            startTimer(for: id)
        }
    }

    func setVoiceOverFocus(_ focused: Bool, card id: UUID) {
        if focused {
            voiceOverFocus.insert(id)
        } else if voiceOverFocus.remove(id) != nil {
            startTimer(for: id)
        }
    }

    private func fanOut() {
        guard !model.isFannedOut, model.cards.count > 1 else {
            return
        }
        settleTask?.cancel()
        layout(for: model.cards, fannedOut: true, growOnly: true)
        model.isFannedOut = true
        followShadow()
        watchPointer()
        settle()
    }

    private func foldIfPointerLeft() {
        guard model.isFannedOut, !isPointerOverStack else {
            return
        }
        fold()
        settle()
    }

    private func fold() {
        stopWatchingPointer()
        guard model.isFannedOut else {
            return
        }
        model.isFannedOut = false
        followShadow()
    }

    private func watchPointer() {
        guard pointerMonitors.isEmpty else {
            return
        }
        let check: @Sendable (NSEvent) -> Void = { [weak self] _ in
            MainActor.assumeIsolated {
                self?.foldIfPointerLeft()
            }
        }
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved, handler: check) {
            pointerMonitors.append(monitor)
        }
        if let monitor = NSEvent.addLocalMonitorForEvents(matching: .mouseMoved, handler: { event in
            check(event)
            return event
        }) {
            pointerMonitors.append(monitor)
        }
    }

    private func stopWatchingPointer() {
        pointerMonitors.forEach(NSEvent.removeMonitor)
        pointerMonitors.removeAll()
    }

    private func startTimer(for id: UUID) {
        timers[id]?.cancel()
        let duration = Preferences().quickAccessDuration
        guard duration > 0 else {
            return
        }
        timers[id] = Task { [weak self] in
            try? await Task.sleep(for: .seconds(duration))
            guard !Task.isCancelled, let self else {
                return
            }
            if self.isPointerOverStack || !self.voiceOverFocus.isEmpty {
                self.startTimer(for: id)
            } else {
                self.remove(id)
            }
        }
    }

    private var isPointerOverStack: Bool {
        guard let panel, panel.isVisible else {
            return false
        }
        return panel.frame.contains(NSEvent.mouseLocation)
    }

    private func ensurePanel() {
        if panel == nil {
            let panel = FloatingPanelWindow(contentRect: .zero)
            panel.level = .floating
            panel.becomesKeyOnlyIfNeeded = true
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            panel.isReleasedWhenClosed = false
            panel.contentView = NSView(hosting: QuickAccessView(model: model, controller: self))
            drag.watch(panel)
            self.panel = panel
        }
    }

    static var cardEdgeInset: CGFloat { inset + QuickAccessLayout.padding }

    func cardsTop(on screen: NSScreen) -> CGFloat? {
        guard let panel, panel.isVisible, !model.cards.isEmpty, panel.screen == screen else {
            return nil
        }
        return panel.frame.maxY - QuickAccessLayout.padding
    }

    private func layout() {
        layout(for: model.cards)
    }

    private func layout(for cards: [QuickAccessCard], fannedOut: Bool? = nil, growOnly: Bool = false) {
        guard let panel else {
            return
        }
        var size = QuickAccessLayout(cardHeights: cards.map(\.height), fannedOut: fannedOut ?? model.isFannedOut).size
        if growOnly, panel.isVisible {
            size.height = max(size.height, panel.frame.height)
        }
        let screen = NSScreen.underPointer ?? NSScreen.screens[0]
        let visible = screen.visibleFrame
        let x = Preferences().quickAccessPosition == .left ? visible.minX + Self.inset : visible.maxX - Self.inset - size.width
        let origin = CGPoint(x: x, y: visible.minY + Self.inset)
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
    }

    func actions(for card: QuickAccessCard) -> [QuickAccessCardAction?] {
        var actions: [QuickAccessCardAction?] = [
            QuickAccessCardAction(title: String(localized: "Copy")) { self.copy(card) },
            QuickAccessCardAction(title: String(localized: "Copy Path")) { self.copyPath(card) },
        ]
        actions.append(QuickAccessCardAction(title: String(localized: "Save As…")) { self.saveAs(card) })
        actions.append(nil)
        actions.append(QuickAccessCardAction(title: card.isVideo ? String(localized: "Edit Video") : String(localized: "Annotate")) { self.annotate(card) })
        if card.isVideo {
            actions.append(QuickAccessCardAction(title: String(localized: "Export GIF")) { self.exportGIF(card) })
        } else {
            actions.append(QuickAccessCardAction(title: String(localized: "Pin to Screen")) { self.pin(card) })
        }
        actions.append(QuickAccessCardAction(title: String(localized: "Show in Finder")) { self.showInFinder(card) })
        return actions
    }

    func copy(_ card: QuickAccessCard) {
        if card.isVideo {
            Clipboard.copy(fileURL: card.fileURL)
        } else if !Clipboard.copy(imageAt: card.styledURL ?? card.fileURL) {
            Toast.error("Couldn't read \(card.fileURL.lastPathComponent)")
            return
        }
        confirm("Copied", on: card.id)
    }

    func copyPath(_ card: QuickAccessCard) {
        Clipboard.copy(string: card.fileURL.path)
        confirm("Copied path", on: card.id)
    }

    private func confirm(_ message: LocalizedStringResource, on id: UUID) {
        guard let index = model.cards.firstIndex(where: { $0.id == id }) else {
            return
        }
        let confirmation = ActionConfirmation(message)
        model.cards[index].confirmation = confirmation
        confirmation.announce()
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: ActionConfirmation.duration)
            guard let self, let index = self.model.cards.firstIndex(where: { $0.id == id }),
                  self.model.cards[index].confirmation?.id == confirmation.id else {
                return
            }
            self.model.cards[index].confirmation = nil
        }
    }

    func saveAs(_ card: QuickAccessCard) {
        let savePanel = NSSavePanel()
        savePanel.nameFieldStringValue = card.fileURL.lastPathComponent
        savePanel.directoryURL = Preferences().saveFolder
        NSApp.activate()
        guard savePanel.runModal() == .OK, let destination = savePanel.url else {
            return
        }
        let source = card.fileURL
        if destination.resolvingSymlinksInPath().standardizedFileURL == source.resolvingSymlinksInPath().standardizedFileURL {
            Toast.done("Saved \(destination.lastPathComponent)")
            return
        }
        do {
            if FileManager.default.fileExists(atPath: destination.path) {
                let temporary = destination.deletingLastPathComponent().appendingPathComponent(".\(UUID().uuidString)-\(destination.lastPathComponent)")
                defer { try? FileManager.default.removeItem(at: temporary) }
                try FileManager.default.copyItem(at: source, to: temporary)
                _ = try FileManager.default.replaceItemAt(destination, withItemAt: temporary)
            } else {
                try FileManager.default.copyItem(at: source, to: destination)
            }
            Toast.done("Saved \(destination.lastPathComponent)")
        } catch {
            Toast.error("Couldn't save: \(error.localizedDescription)")
        }
    }

    func annotate(_ card: QuickAccessCard) {
        remove(card.id)
        onAnnotate?(card.fileURL)
    }

    func pin(_ card: QuickAccessCard) {
        PinController.shared.pin(card.styledURL ?? card.fileURL, styled: card.styledURL != nil, from: screenFrame(of: card.id)) { [weak self] in
            self?.remove(card.id)
        }
    }

    private func screenFrame(of id: UUID) -> CGRect? {
        guard let panel, let frame = windowFrame(of: id) else {
            return nil
        }
        return frame.offsetBy(dx: panel.frame.minX, dy: panel.frame.minY)
    }

    func windowFrame(of id: UUID) -> CGRect? {
        guard let panel, panel.isVisible, let index = model.cards.firstIndex(where: { $0.id == id }) else {
            return nil
        }
        let layout = model.layout
        guard layout.placements.indices.contains(index) else {
            return nil
        }
        return layout.placements[index].frame
    }

    func card(at point: CGPoint) -> UUID? {
        model.layout.card(at: point).flatMap { model.cards.indices.contains($0) ? model.cards[$0].id : nil }
    }

    func card(withID id: UUID) -> QuickAccessCard? {
        model.cards.first { $0.id == id }
    }

    func dragBegan(_ id: UUID) {
        guard let index = model.cards.firstIndex(where: { $0.id == id }) else {
            return
        }
        withAnimation(Motion.reduced ? nil : Motion.fade) {
            model.cards[index].isLifted = true
        }
    }

    func dragEnded(_ id: UUID, dropped: Bool) {
        guard let index = model.cards.firstIndex(where: { $0.id == id }) else {
            return
        }
        guard dropped else {
            withAnimation(Motion.reduced ? nil : Motion.arrive) {
                model.cards[index].isLifted = false
            }
            return
        }
        model.cards[index].wasDropped = true
        afterSwiftUIRendersTheState { [weak self] in
            self?.remove(id)
        }
    }

    func showInFinder(_ card: QuickAccessCard) {
        NSWorkspace.shared.activateFileViewerSelecting([card.fileURL])
    }

    func exportGIF(_ card: QuickAccessCard) {
        onExportGIF?(card.fileURL)
    }
}
