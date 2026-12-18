import AppKit
import os
import ShotCore

private let log = Logger.shot("editor")

private final class EditorWindow: NSWindow {
    var onCommand: ((String, Bool, Bool) -> Bool)?
    var undoing: EditorUndo?

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let command = EditorUndo.command(in: event)
        if command.isUndo, let undoing {
            undoing.perform(redo: command.redo, in: self)
            return true
        }
        if RunsTextField.finishTyping(on: event, in: self) {
            return true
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
}

@MainActor
final class EditorWindowController: NSObject, NSWindowDelegate, NSMenuItemValidation {
    private static var open: [EditorWindowController] = []
    static var isAnyOpen: Bool { !open.isEmpty }
    static var hasUnsavedChanges: Bool { open.contains { $0.model.isDirty } }

    static func releaseCachesIfNoEditorIsOpen() {
        if !isAnyOpen, !VideoEditorWindowController.isAnyOpen {
            AnnotationRenderer.releaseCaches()
        }
    }

    private let model: EditorModel
    private let opened: URL
    private var afterClose: (() -> Void)?
    private let window: NSWindow
    private let canvas: EditorCanvasView
    private var discarding = false
    private var quitReply: ((Bool) -> Void)?

    static func confirmQuit() async -> Bool {
        for controller in open where controller.model.isDirty {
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

    @discardableResult
    static func open(_ url: URL, newCaptureStyle: CopiedStyle? = nil, flat: Bool = false) -> NSWindow? {
        if let existing = open.first(where: { $0.opened == url || $0.model.version == url }) {
            existing.show()
            return existing.window
        }
        let opening = Perf.begin("Window open")
        let saved = flat ? nil : VersionWriter.savedLayers(of: url, in: .app)
        let file = saved.map { ProjectStore.app.keeps($0.original) ? url : $0.original } ?? url
        guard let image = saved?.image ?? ImageCodec.image(at: url) else {
            let reason = FileManager.default.fileExists(atPath: url.path) ? String(localized: "it isn't an image Shot can read") : String(localized: "it doesn't exist")
            Toast.error("Can't open \(url.lastPathComponent): \(reason)")
            return nil
        }
        let model = EditorModel(
            fileURL: file, image: image, scale: ImageCodec.scale(ofFileAt: file), windowShadow: ImageCodec.hasWindowShadow(ofFileAt: file),
            newCaptureStyle: saved == nil ? newCaptureStyle : nil, layers: saved?.layers, version: url, pristine: saved?.original
        )
        let controller = EditorWindowController(model: model, opened: url)
        open.append(controller)
        controller.show()
        Perf.measureWindowOpen("editor", since: opening)
        log.notice("Editor opened: \(url.path)\(saved == nil ? "" : " with its layers")")
        return controller.window
    }

    private init(model: EditorModel, opened: URL) {
        self.model = model
        self.opened = opened
        canvas = EditorCanvasView(model: model)
        let pointSize = CGSize(width: CGFloat(model.document.base.width) / model.scale, height: CGFloat(model.document.base.height) / model.scale)
        let visible = (NSScreen.underPointer ?? NSScreen.screens[0]).visibleFrame
        let size = CGSize(width: min(max(pointSize.width + 60, EditorTitleBarMetrics.minimumWindowWidth), visible.width * 0.85), height: min(max(pointSize.height + 150, 480), visible.height * 0.85))
        let editorWindow = EditorWindow()
        window = editorWindow
        super.init()

        GlassWindow.make(editorWindow, size: size, title: model.fileURL.lastPathComponent, resizable: true) {
            EditorRootView(model: model, canvas: canvas)
        }
        window.delegate = self
        window.minSize = NSSize(width: EditorTitleBarMetrics.minimumWindowWidth, height: 420)

        editorWindow.onCommand = { [weak self] key, shift, option in
            self?.handleCommand(key, shift: shift, option: option) ?? false
        }
        editorWindow.undoing = EditorUndo(
            canUndo: { [model] in model.history.canUndo },
            canRedo: { [model] in model.history.canRedo },
            undo: { [model] in model.undo() },
            redo: { [model] in model.redo() },
            finishEditing: { [weak self] in
                guard let self else { return }
                model.commitPendingText?()
                window.makeFirstResponder(canvas)
            },
            isTypingOnCanvas: { [model] in model.editingText != nil }
        )
    }

    private func show() {
        GlassWindow.present(window)
        window.makeFirstResponder(canvas)
    }

    private func handleCommand(_ key: String, shift: Bool, option: Bool) -> Bool {
        if canvas.isEditingText || window.firstResponder is NSText, key != "s", key != "w" {
            return false
        }
        switch key {
        case "c" where option:
            model.copyStyle()
        case "v" where option:
            model.pasteStyle()
        case "c":
            if !model.copySelection() {
                Task { await model.copy() }
            }
        case "v":
            return model.paste()
        case "x":
            return model.cutAnnotation()
        case "a":
            return model.selectAllMarks()
        case "d":
            return model.duplicateSelection()
        case "=", "+":
            canvas.zoomIn()
        case "-":
            canvas.zoomOut()
        case "0":
            canvas.zoomToFit()
        case "1":
            canvas.zoomToActualSize()
        case "l":
            model.toggleLayers()
        case "i" where shift:
            model.showsImagePicker = true
        case "]":
            model.moveSelectedLayers(option ? .toFront : .forward)
        case "[":
            model.moveSelectedLayers(option ? .toBack : .backward)
        case "s":
            Task { await model.save() }
        case "w":
            window.performClose(nil)
        default:
            return false
        }
        return true
    }

    @objc func cut(_ sender: Any?) {
        _ = model.cutAnnotation()
    }

    @objc func selectAll(_ sender: Any?) {
        _ = model.selectAllMarks()
    }

    @objc func bringToFront(_ sender: Any?) {
        model.moveSelectedLayers(.toFront)
    }

    @objc func bringForward(_ sender: Any?) {
        model.moveSelectedLayers(.forward)
    }

    @objc func sendBackward(_ sender: Any?) {
        model.moveSelectedLayers(.backward)
    }

    @objc func sendToBack(_ sender: Any?) {
        model.moveSelectedLayers(.toBack)
    }

    @objc func copyStyle(_ sender: Any?) {
        model.copyStyle()
    }

    @objc func pasteStyle(_ sender: Any?) {
        model.pasteStyle()
    }

    @objc func resetStyle(_ sender: Any?) {
        model.resetToolOptions()
    }

    @objc func applyStyleToAllImages(_ sender: Any?) {
        model.applyStyleToAllImages()
    }

    @objc func flatten(_ sender: Any?) {
        afterClose = { [model] in
            if let version = model.version {
                Self.open(version, flat: true)
            }
        }
        window.performClose(nil)
    }

    @objc func revertToOriginal(_ sender: Any?) {
        guard model.canRevert, let file = model.version, let pristine = model.pristine else {
            return
        }
        discarding = true
        afterClose = {
            do {
                try VersionWriter.revert(file, to: pristine)
                Self.open(file)
            } catch {
                Toast.error("Couldn't revert: \(error.localizedDescription)")
            }
        }
        window.performClose(nil)
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard model.isDirty, !discarding else {
            return true
        }
        guard sender.attachedSheet == nil else {
            cancelClose()
            return false
        }
        let alert = NSAlert()
        alert.messageText = String(localized: "Save changes to \(model.fileURL.lastPathComponent)?")
        alert.informativeText = String(localized: "Your edits are lost if you discard them.")
        alert.addButton(withTitle: String(localized: "Save"))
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

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(copyStyle(_:)): model.styleTarget != nil
        case #selector(cut(_:)): model.selection?.isLocked == false
        case #selector(selectAll(_:)): !model.selectableIDs.isEmpty
        case #selector(bringToFront(_:)), #selector(bringForward(_:)), #selector(sendBackward(_:)), #selector(sendToBack(_:)):
            !model.selectedIDs.isEmpty && model.editingText == nil
        case #selector(pasteStyle(_:)), #selector(applyStyleToAllImages(_:)): model.canPasteStyle && model.editingText == nil
        case #selector(resetStyle(_:)): model.styleBarContent != nil && model.canResetToolOptions
        case #selector(flatten(_:)): model.version != nil
        case #selector(revertToOriginal(_:)): model.canRevert
        default: true
        }
    }

    func windowDidResignKey(_ notification: Notification) {
        canvas.releaseSpace()
    }

    func windowWillClose(_ notification: Notification) {
        resolveQuit(true)
        Self.open.removeAll { $0 === self }
        afterClose?()
        afterClose = nil
        Self.releaseCachesIfNoEditorIsOpen()
    }
}
