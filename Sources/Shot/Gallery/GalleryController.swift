import AppKit
import ShotCore

@MainActor
final class GalleryController {
    static let shared = GalleryController()

    var onEdit: ((URL) -> Void)? {
        get { model.onEdit }
        set { model.onEdit = newValue }
    }

    var onExportGIF: ((URL) -> Void)? {
        get { model.onExportGIF }
        set { model.onExportGIF = newValue }
    }

    var onScreenshot: (() -> Void)?

    let model = GalleryModel()

    func handleZoom(_ event: NSEvent) -> Bool {
        guard model.previewing == nil, model.trashRequest == nil else {
            return false
        }
        switch event.type {
        case .magnify:
            model.zoom(scaledBy: 1 + event.magnification)
        case .scrollWheel where event.modifierFlags.contains(.command) && event.scrollingDeltaY != 0:
            model.zoom(scaledBy: Gallery.zoomFactor(scrollDelta: event.scrollingDeltaY, precise: event.hasPreciseScrollingDeltas))
        default:
            return false
        }
        return true
    }

    private func isTyping(in window: NSWindow) -> Bool {
        window.firstResponder is NSText
    }

    func handleCommand(_ key: String, shift: Bool, in window: NSWindow) -> Bool {
        guard model.trashRequest == nil else {
            return false
        }
        if model.previewing != nil, ["=", "+", "-", "a"].contains(key) {
            return true
        }
        switch key {
        case "w":
            window.performClose(nil)
        case "f":
            model.closePreview()
            model.searchFocusRequest += 1
        case "=", "+":
            model.zoom(by: 30)
        case "-":
            model.zoom(by: -30)
        case "a" where !isTyping(in: window):
            if shift {
                model.clearSelection()
            } else {
                model.selectAll()
            }
        case "c" where !isTyping(in: window) && !model.selection.isEmpty:
            model.copy(model.selectedItems)
        case "r" where !isTyping(in: window) && !model.selection.isEmpty:
            model.reveal(model.selectedItems)
        case "z" where !isTyping(in: window) && !shift && model.canUndoTrash:
            model.undoTrash()
        case "\u{7f}" where !isTyping(in: window):
            model.trash(model.selectedItems)
        default:
            return false
        }
        return true
    }

    func handleKey(_ event: NSEvent, in window: NSWindow) -> Bool {
        guard event.modifierFlags.intersection([.command, .option, .control]).isEmpty, model.trashRequest == nil else {
            return false
        }
        if isTyping(in: window) {
            guard event.key == .escape else {
                return false
            }
            window.makeFirstResponder(nil)
            model.searchBlurRequest += 1
            return true
        }
        if model.previewing != nil {
            return handlePreviewKey(event, in: window)
        }
        let extending = event.modifierFlags.contains(.shift)
        switch event.key {
        case .leftArrow: model.move(.left, extending: extending)
        case .rightArrow: model.move(.right, extending: extending)
        case .downArrow: model.move(.down, extending: extending)
        case .upArrow: model.move(.up, extending: extending)
        case .home: model.move(.first, extending: extending)
        case .end: model.move(.last, extending: extending)
        case .returnKey, .keypadEnter:
            guard !model.selection.isEmpty else {
                return false
            }
            model.edit(model.selectedItems)
        case .space:
            guard !model.selection.isEmpty else {
                return false
            }
            model.previewSelection()
        case .delete, .forwardDelete:
            guard !model.selection.isEmpty else {
                return false
            }
            model.askToTrash(model.selectedItems)
        case .escape:
            guard !model.selection.isEmpty else {
                return false
            }
            model.clearSelection()
        default:
            return false
        }
        return true
    }

    private func handlePreviewKey(_ event: NSEvent, in window: NSWindow) -> Bool {
        switch event.key {
        case .leftArrow, .upArrow: model.stepPreview(by: -1)
        case .rightArrow, .downArrow: model.stepPreview(by: 1)
        case .home: model.previewEnd(last: false)
        case .end: model.previewEnd(last: true)
        case .space, .escape: model.closePreview()
        case .returnKey, .keypadEnter: model.edit(model.selectedItems)
        case .delete, .forwardDelete: model.askToTrash(model.selectedItems)
        default: return false
        }
        return true
    }
}
