import CoreGraphics
import Foundation

public enum EditorMenuCommand: Hashable, Sendable {
    case editText, rename, editCaption
    case cropImage, resetCrop, liftSubject, saveAsSticker
    case cut, copy, paste, duplicate, delete, selectAll
    case arrange, move(LayerMove), lock, unlock, hide, show, copyStyle, pasteStyle
    case copyImage, addImage, addSticker, zoomToFit
    case splitHere, deleteClip, cutSelection

    public var submenu: [EditorMenuCommand] {
        self == .arrange ? [.move(.toFront), .move(.forward), .move(.backward), .move(.toBack)] : []
    }

    public var title: String {
        switch self {
        case .editText: String(localized: "Edit Text")
        case .rename: String(localized: "Rename")
        case .editCaption: String(localized: "Edit Caption")
        case .cropImage: String(localized: "Crop Image")
        case .resetCrop: String(localized: "Reset Crop")
        case .liftSubject: String(localized: "Lift Subject")
        case .saveAsSticker: String(localized: "Save as Sticker")
        case .cut: String(localized: "Cut")
        case .copy: String(localized: "Copy")
        case .paste: String(localized: "Paste")
        case .duplicate: String(localized: "Duplicate")
        case .delete: String(localized: "Delete")
        case .selectAll: String(localized: "Select All")
        case .arrange: String(localized: "Arrange")
        case .move(.toFront): String(localized: "Bring to Front")
        case .move(.forward): String(localized: "Bring Forward")
        case .move(.backward): String(localized: "Send Backward")
        case .move(.toBack): String(localized: "Send to Back")
        case .lock: String(localized: "Lock")
        case .unlock: String(localized: "Unlock")
        case .hide: String(localized: "Hide")
        case .show: String(localized: "Show")
        case .copyStyle: String(localized: "Copy Style")
        case .pasteStyle: String(localized: "Paste Style")
        case .copyImage: String(localized: "Copy Image")
        case .addImage: String(localized: "Add Image…")
        case .addSticker: String(localized: "Add Sticker…")
        case .zoomToFit: String(localized: "Zoom to Fit")
        case .splitHere: String(localized: "Split Here")
        case .deleteClip: String(localized: "Delete Clip")
        case .cutSelection: String(localized: "Cut Selection")
        }
    }
}

public struct EditorMenuItem: Equatable, Sendable {
    public let command: EditorMenuCommand
    public let isEnabled: Bool

    public init(_ command: EditorMenuCommand, isEnabled: Bool = true) {
        self.command = command
        self.isEnabled = isEnabled
    }
}

public enum EditorMenu {
    public enum Surface: Sendable {
        case canvas, layers
    }

    public struct Marks: Sendable {
        public var surface: Surface
        public var canArrange: Bool
        public var canCopyStyle: Bool
        public var canPasteStyle: Bool

        public init(surface: Surface, canArrange: Bool, canCopyStyle: Bool, canPasteStyle: Bool) {
            self.surface = surface
            self.canArrange = canArrange
            self.canCopyStyle = canCopyStyle
            self.canPasteStyle = canPasteStyle
        }
    }

    public static func marks(_ marks: [Annotation], _ state: Marks) -> [[EditorMenuItem]] {
        guard let first = marks.first else {
            return []
        }
        let single = marks.count == 1 ? first : nil
        if state.surface == .canvas, let single, single.isLocked {
            return groups([[.init(.unlock)], [.init(.copy)] + items([(.copyStyle, state.canCopyStyle)])])
        }
        var object: [EditorMenuItem] = []
        if let single {
            let editable = !single.isLocked && !single.isHidden
            object += items([
                (.rename, state.surface == .layers),
                (.editText, editable && single.takesTyping),
                (.cropImage, editable && single.isCroppableImage),
                (.resetCrop, editable && single.isCroppableImage && single.imageCrop != nil),
                (.liftSubject, !single.isLocked && single.isCroppableImage),
                (.saveAsSticker, !single.isLocked && single.isCroppableImage),
            ])
        }
        let allLocked = marks.allSatisfy(\.isLocked)
        var clipboard = [
            EditorMenuItem(.cut, isEnabled: single != nil && !allLocked),
            EditorMenuItem(.copy, isEnabled: single != nil),
            EditorMenuItem(.duplicate),
        ]
        clipboard += items([(.delete, !allLocked)])
        let arranging = items([
            (.arrange, state.canArrange),
            (allLocked ? .unlock : .lock, true),
            (marks.allSatisfy(\.isHidden) ? .show : .hide, state.surface == .layers),
            (.copyStyle, single != nil && state.canCopyStyle),
            (.pasteStyle, state.canPasteStyle),
        ])
        return groups([object, clipboard, arranging])
    }

    public static func canvas(hasMarks: Bool, canPaste: Bool, isZoomed: Bool) -> [[EditorMenuItem]] {
        groups([
            [.init(.copyImage), .init(.paste, isEnabled: canPaste)] + items([(.selectAll, hasMarks)]),
            [.init(.addImage), .init(.addSticker)],
            items([(.zoomToFit, isZoomed)]),
        ])
    }

    public struct TimelineItem: Sendable {
        public var isAnnotation = false
        public var isCaption = false
        public var canSplit = false
        public var canDelete = false
        public var canArrange = false
        public var canCopyStyle = false
        public var canPasteStyle = false
        public var hasSelection = false

        public init() {}
    }

    public static func timeline(_ item: TimelineItem) -> [[EditorMenuItem]] {
        let styling = items([(.copyStyle, item.canCopyStyle), (.pasteStyle, item.canPasteStyle)])
        let cutting = items([(.cutSelection, item.hasSelection)])
        guard item.isAnnotation else {
            return groups([cutting, items([(.splitHere, item.canSplit), (.deleteClip, item.canDelete)]), styling])
        }
        return groups([
            cutting,
            [.init(item.isCaption ? .editCaption : .rename)],
            items([(.delete, item.canDelete)]),
            items([(.arrange, item.canArrange)]) + styling,
        ])
    }

    public static func preview(editsText: Bool, _ item: TimelineItem) -> [[EditorMenuItem]] {
        groups([
            items([(.editText, editsText)]),
            items([(.delete, item.canDelete)]),
            items([(.arrange, item.canArrange), (.copyStyle, item.canCopyStyle), (.pasteStyle, item.canPasteStyle)]),
        ])
    }

    private static func items(_ candidates: [(EditorMenuCommand, Bool)]) -> [EditorMenuItem] {
        candidates.filter(\.1).map { EditorMenuItem($0.0) }
    }

    private static func groups(_ groups: [[EditorMenuItem]]) -> [[EditorMenuItem]] {
        groups.filter { !$0.isEmpty }
    }
}

extension Annotation {
    public var takesTyping: Bool {
        switch kind {
        case .text, .note: true
        case .arrow, .line, .shape, .highlight, .pixelate, .blur, .spotlight, .counter, .freehand, .marker: false
        case .image: takesStickerText
        }
    }
}
