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
            guard event.keyCode == 53 else {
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
        switch event.keyCode {
        case 123: model.move(.left, extending: extending)
        case 124: model.move(.right, extending: extending)
        case 125: model.move(.down, extending: extending)
        case 126: model.move(.up, extending: extending)
        case 115: model.move(.first, extending: extending)
        case 119: model.move(.last, extending: extending)
        case 36, 76:
            guard !model.selection.isEmpty else {
                return false
            }
            model.edit(model.selectedItems)
        case 49:
            guard !model.selection.isEmpty else {
                return false
            }
            model.previewSelection()
        case 51, 117:
            guard !model.selection.isEmpty else {
                return false
            }
            model.askToTrash(model.selectedItems)
        case 53:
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
        switch event.keyCode {
        case 123, 126: model.stepPreview(by: -1)
        case 124, 125: model.stepPreview(by: 1)
        case 115: model.previewEnd(last: false)
        case 119: model.previewEnd(last: true)
        case 49, 53: model.closePreview()
        case 36, 76: model.edit(model.selectedItems)
        case 51, 117: model.askToTrash(model.selectedItems)
        default: return false
        }
        return true
    }
}
