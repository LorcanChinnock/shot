import AppKit
import os
import ShotCore

private let log = Logger.shot("video-editor")

private final class VideoEditorWindow: NSWindow {
    var onCommand: ((String, Bool, Bool) -> Bool)?
    var onKey: ((NSEvent) -> Bool)?
    var undoing: EditorUndo?

    private var isEditingText: Bool { firstResponder is NSText }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let command = EditorUndo.command(in: event)
        if command.isUndo, let undoing {
            undoing.perform(redo: command.redo, in: self)
            return true
        }
        if RunsTextField.finishTyping(on: event, in: self) {
            return true
        }
        guard !isEditingText else {
            return super.performKeyEquivalent(with: event)
        }
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags.contains(.command), let key = event.charactersIgnoringModifiers?.lowercased(), onCommand?(key, flags.contains(.shift), flags.contains(.option)) == true {
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    @objc func undo(_ sender: Any?) {
        undoing?.perform(redo: false, in: self)
    }

    @objc func redo(_ sender: Any?) {
        undoing?.perform(redo: true, in: self)
    }

    override func validateUserInterfaceItem(_ item: NSValidatedUserInterfaceItem) -> Bool {
        if let undoing, item.action == #selector(undo(_:)) || item.action == #selector(redo(_:)) {
            return undoing.route(redo: item.action == #selector(redo(_:)), in: self).isEnabled
        }
        return super.validateUserInterfaceItem(item)
    }

    override func keyDown(with event: NSEvent) {
        if !isEditingText, onKey?(event) == true {
            return
        }
        super.keyDown(with: event)
    }
}

@MainActor
final class VideoEditorWindowController: NSObject, NSWindowDelegate, NSMenuItemValidation {
    private static var open: [VideoEditorWindowController] = []
    static var isAnyOpen: Bool { !open.isEmpty }
    static var hasUnsavedChanges: Bool { open.contains { $0.model.hasUnsavedChanges } }

    private let model: VideoEditorModel
    private let opened: URL
    private var afterClose: (() -> Void)?
    private let window: NSWindow
    private var appliedExtraHeight: CGFloat = 0
    private var discarding = false
    private var quitReply: ((Bool) -> Void)?

    static func confirmQuit() async -> Bool {
        for controller in open where controller.model.hasUnsavedChanges {
            guard await controller.askBeforeQuit() else {
                return false
            }
        }
        return true
    }

    private func askBeforeQuit() async -> Bool {
        GlassWindow.present(window)
        return await withCheckedContinuation { continuation in
            quitReply = { continuation.resume(returning: $0) }
            if windowShouldClose(window) {
                resolveQuit(true)
            }
        }
    }

    private func resolveQuit(_ proceed: Bool) {
        let reply = quitReply
        quitReply = nil
        reply?(proceed)
    }

    static func open(_ url: URL, flat: Bool = false) {
        if let existing = existing(url) {
            GlassWindow.present(existing.window)
            return
        }
        let opening = Perf.begin("Window open")
        let saved = flat ? nil : VersionWriter.project(of: url, in: .app)
        let file = saved?.original ?? url
        Task {
            let model = VideoEditorModel(fileURL: file, restoring: saved?.project, version: url)
            do {
                try await model.load()
            } catch {
                model.teardown()
                Toast.error("Can't open \(url.lastPathComponent): \(error.localizedDescription)")
                return
            }
            if let existing = existing(url) {
                model.teardown()
                GlassWindow.present(existing.window)
                return
            }
            let controller = VideoEditorWindowController(model: model, opened: url)
            open.append(controller)
            GlassWindow.present(controller.window)
            Perf.measureWindowOpen("video editor", since: opening)
            if let missing = saved?.missing, !missing.isEmpty {
                Toast.error("Opened without \(missing.map(\.lastPathComponent).formatted(.list(type: .and))), which can't be found")
            }
            log.notice("Video editor opened: \(url.path)\(saved == nil ? "" : " with its project")")
        }
    }

    private static func existing(_ url: URL) -> VideoEditorWindowController? {
        open.first { $0.opened == url || $0.model.version == url }
    }

    private init(model: VideoEditorModel, opened: URL) {
        self.model = model
        self.opened = opened
        let visible = (NSScreen.underPointer ?? NSScreen.screens[0]).visibleFrame
        let width = min(max(880, visible.width * 0.6), visible.width * 0.85)
        let playerHeight = min((width - VideoWell.sideInset * 2) / model.aspectRatio, visible.height * 0.55)
        let size = CGSize(width: width, height: playerHeight + VideoEditorRootView.chromeHeight)
        let editorWindow = VideoEditorWindow()
        window = editorWindow
        super.init()

        GlassWindow.make(editorWindow, size: size, title: model.fileURL.lastPathComponent, resizable: true) {
            VideoEditorRootView(model: model)
        }
        window.delegate = self
        window.minSize = NSSize(width: 880, height: VideoEditorRootView.playerFloor + VideoEditorRootView.chromeHeight)

        model.onLayoutChanged = { [weak self] in
            self?.fitWindowToTracks()
        }
        fitWindowToTracks(animate: false)
        editorWindow.onCommand = { [weak self] key, shift, option in
            self?.handleCommand(key, shift: shift, option: option) ?? false
        }
        editorWindow.onKey = { [weak self] event in
            self?.handleKey(event) ?? false
        }
        editorWindow.undoing = EditorUndo(
            canUndo: { [model] in model.history.canUndo },
            canRedo: { [model] in model.history.canRedo },
            undo: { [model] in model.undo() },
            redo: { [model] in model.redo() },
            finishEditing: { [model, weak editorWindow] in
                model.commitPendingText?()
                editorWindow?.makeFirstResponder(nil)
            },
            isTypingOnCanvas: { [model] in model.editingText != nil }
        )
    }

    private func fitWindowToTracks(animate: Bool = true) {
        let extra = model.tracksExtraHeight
        guard extra != appliedExtraHeight else {
            return
        }
        let visible = (window.screen ?? NSScreen.main)?.visibleFrame ?? window.frame
        window.minSize.height = min(VideoEditorRootView.playerFloor + VideoEditorRootView.chromeHeight + extra, visible.height)
        var frame = window.frame
        let height = min(max(window.minSize.height, frame.height + extra - appliedExtraHeight), visible.height)
        frame.origin.y += frame.height - height
        frame.size.height = height
        frame.origin.y = min(max(frame.origin.y, visible.minY), visible.maxY - height)
        appliedExtraHeight = extra
        window.setFrame(frame, display: true, animate: animate && !Motion.reduced)
    }

    private func handleCommand(_ key: String, shift: Bool, option: Bool) -> Bool {
        switch key {
        case "c" where option:
            model.copyStyle()
        case "v" where option:
            model.pasteStyle()
        case "i" where option:
            model.toggleInspector()
        case "c":
            Task { await model.copy() }
        case "s":
            Task { await model.save() }
        case "=", "+":
            model.zoom(bySteps: 1)
        case "-":
            model.zoom(bySteps: -1)
        case "0":
            model.resetZoom()
        case "]":
            return model.moveSelectedClip(option ? .toFront : .forward)
        case "[":
            return model.moveSelectedClip(option ? .toBack : .backward)
        case "w":
            window.performClose(nil)
        default:
            return false
        }
        return true
    }

    private func handleKey(_ event: NSEvent) -> Bool {
        if model.voiceover.isActive {
            if event.key == .space || event.key == .escape {
                model.toggleVoiceover()
            }
            return true
        }
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        if model.isCropping, let arrow = event.key?.arrow(step: modifiers.contains(.shift) ? KeyboardArea.fineStep : KeyboardArea.step),
           modifiers.subtracting([.option, .shift]).isEmpty {
            return model.stepCrop(right: arrow.right, up: arrow.up, resizing: modifiers.contains(.option), announcing: !event.isARepeat)
        }
        if modifiers == .option, !model.isCropping {
            switch event.key {
            case .leftArrow: return model.selectAdjacentClip(forward: false)
            case .rightArrow: return model.selectAdjacentClip(forward: true)
            case .upArrow: return model.moveToAdjacentLane(down: false)
            case .downArrow: return model.moveToAdjacentLane(down: true)
            default: return false
            }
        }
        guard event.modifierFlags.intersection([.command, .option, .control]).isEmpty else {
            return false
        }
        if event.modifierFlags.contains(.shift) {
            switch event.key {
            case .leftArrow: model.seek(to: max(model.range.start, model.currentTime - 1))
            case .rightArrow: model.seek(to: min(model.range.end, model.currentTime + 1))
            default: return false
            }
            return true
        }
        if model.isCropping {
            switch event.key {
            case .returnKey, .keypadEnter: model.applyCrop()
            case .escape: model.cancelCrop()
            case .delete, .forwardDelete: model.resetCrop()
            default: return false
            }
            return true
        }
        switch event.key {
        case .c:
            return model.cropFromDrawTools()
        case .home:
            model.seek(to: model.range.start)
        case .end:
            model.seek(to: model.range.end)
        case .space:
            model.togglePlay()
        case .leftArrow:
            model.step(-1)
        case .rightArrow:
            model.step(1)
        case .delete, .forwardDelete:
            return model.deleteSelectedKeyframe() || model.cutSelection() || model.deleteSelectedClip()
        case .returnKey, .keypadEnter:
            return !event.isARepeat && model.editSelectedStickerText()
        case .s:
            return model.split()
        case .k:
            model.toggleAllKeyframes()
        case .n:
            model.toggleSnapping()
        case .i:
            model.markRange(start: true)
        case .o:
            model.markRange(start: false)
        case .escape:
            return model.cancelExport() || model.cancelPauses() || model.clearSelection() || model.escapeAnnotating() || model.closeExportPanel()
        default:
            return false
        }
        return true
    }

    @objc func bringToFront(_ sender: Any?) {
        _ = model.moveSelectedClip(.toFront)
    }

    @objc func bringForward(_ sender: Any?) {
        _ = model.moveSelectedClip(.forward)
    }

    @objc func sendBackward(_ sender: Any?) {
        _ = model.moveSelectedClip(.backward)
    }

    @objc func sendToBack(_ sender: Any?) {
        _ = model.moveSelectedClip(.toBack)
    }

    @objc func copyStyle(_ sender: Any?) {
        model.copyStyle()
    }

    @objc func resetStyle(_ sender: Any?) {
        model.resetToolOptions()
    }

    @objc func pasteStyle(_ sender: Any?) {
        model.pasteStyle()
    }

    @objc func flatten(_ sender: Any?) {
        afterClose = { [model] in
            guard let version = model.version else {
                return
            }
            switch EditorRoute(fileURL: version) {
            case .video: Self.open(version, flat: true)
            case .image: EditorWindowController.open(version, flat: true)
            }
        }
        window.performClose(nil)
    }

    @objc func trimIdleTime(_ sender: Any?) {
        Task { await model.trimIdleTime() }
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(trimIdleTime(_:)): model.canTrimIdleTime
        case #selector(copyStyle(_:)): model.targetStyleKind != nil
        case #selector(bringToFront(_:)), #selector(bringForward(_:)), #selector(sendBackward(_:)), #selector(sendToBack(_:)):
            model.canArrange(model.selectedClipID) && model.editingText == nil
        case #selector(pasteStyle(_:)): model.canPasteStyle
        case #selector(resetStyle(_:)): model.annotationTool != nil && !model.isCropping && model.canResetToolOptions
        case #selector(flatten(_:)): model.version != nil
        default: true
        }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if model.cancelExport() {
            Task {
                await model.exportEnded()
                if windowShouldClose(sender) {
                    sender.close()
                }
            }
            return false
        }
        if model.isFinishingVoiceover {
            Task {
                guard await model.finishedVoiceover() else {
                    cancelClose()
                    return
                }
                if windowShouldClose(sender) {
                    sender.close()
                }
            }
            return false
        }
        guard model.hasUnsavedChanges, !discarding else {
            return true
        }
        guard sender.attachedSheet == nil else {
            cancelClose()
            return false
        }
        let alert = NSAlert()
        alert.messageText = model.isComposite ? String(localized: "Save changes to \(model.fileURL.lastPathComponent) as a copy?") : String(localized: "Save changes to \(model.fileURL.lastPathComponent)?")
        alert.informativeText = String(localized: "Your edits are lost if you discard them.")
        alert.addButton(withTitle: model.isComposite ? String(localized: "Save Copy") : String(localized: "Save"))
        alert.addButton(withTitle: String(localized: "Discard"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        alert.beginSheetModal(for: sender) { [self] response in
            switch response {
            case .alertFirstButtonReturn:
                Task {
                    if await model.save() {
                        sender.close()
                    } else {
                        cancelClose()
                    }
                }
            case .alertSecondButtonReturn:
                discarding = true
                sender.close()
            default:
                cancelClose()
            }
        }
        return false
    }

    private func cancelClose() {
        afterClose = nil
        resolveQuit(false)
    }

    func windowWillClose(_ notification: Notification) {
        resolveQuit(true)
        model.teardown()
        Self.open.removeAll { $0 === self }
        afterClose?()
        afterClose = nil
        EditorWindowController.releaseCachesIfNoEditorIsOpen()
    }
}
