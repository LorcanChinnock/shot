import CoreGraphics
import Foundation

public struct CanvasHint: Equatable, Sendable {
    public struct Part: Equatable, Sendable {
        public let keys: [Key]
        public let action: String

        public init(_ key: Key?, _ action: String) {
            self.init(key.map { [$0] } ?? [], action)
        }

        public init(_ keys: [Key], _ action: String) {
            self.keys = keys
            self.action = action
        }
    }

    public static var either: String { String(localized: "or") }

    public enum Key: Sendable {
        case delete, shift, option, escape, commandReturn

        public var symbol: String {
            switch self {
            case .delete: "⌫"
            case .shift: "⇧"
            case .option: "⌥"
            case .escape: "esc"
            case .commandReturn: "⌘↩"
            }
        }

        public var name: String {
            switch self {
            case .delete: String(localized: "Delete")
            case .shift: String(localized: "Shift")
            case .option: String(localized: "Option")
            case .escape: String(localized: "Escape")
            case .commandReturn: String(localized: "Command-Return")
            }
        }
    }

    public let lead: String
    public let parts: [Part]

    public init(_ lead: String, _ parts: [Part] = []) {
        self.lead = lead
        self.parts = parts
    }

    public var spoken: String {
        ([lead] + parts.map { part in
            part.keys.isEmpty ? part.action : "\(part.keys.map(\.name).joined(separator: " \(Self.either) ")): \(part.action)"
        }).joined(separator: ". ")
    }

    public static let showsFor: Duration = .seconds(4)

    public static func isShown(isFresh: Bool, isDragging: Bool, voiceOver: Bool) -> Bool {
        voiceOver || (isFresh && !isDragging)
    }

    public static func hint(tool: EditorTool, selection: [Annotation], isTyping: Bool) -> CanvasHint? {
        if isTyping {
            return CanvasHint(String(localized: "Typing"), [Part([.escape, .commandReturn], String(localized: "done"))])
        }
        if tool == .crop {
            return nil
        }
        if selection.count > 1 {
            return CanvasHint(
                String(localized: "\(selection.count) selected"),
                [Part(.delete, String(localized: "delete")), Part(.escape, String(localized: "deselect"))]
            )
        }
        if let mark = selection.first {
            if mark.isLocked {
                return CanvasHint(String(localized: "\(mark.kindTitle) locked"), [Part(nil, String(localized: "unlock it in Layers"))])
            }
            return CanvasHint(String(localized: "\(mark.kindTitle) selected"), [Part(.delete, String(localized: "delete")), resizeHint(mark.kind)])
        }
        return toolHint(tool)
    }

    private static func resizeHint(_ kind: Annotation.Kind) -> Part {
        switch kind {
        case .arrow, .line: Part(.shift, String(localized: "snap 45°"))
        case .image: Part(.shift, String(localized: "resize freely"))
        case .shape, .highlight, .pixelate, .blur, .spotlight, .freehand, .marker: Part(.shift, String(localized: "keep proportions"))
        case .text, .note, .counter: Part(.escape, String(localized: "deselect"))
        }
    }

    private static func toolHint(_ tool: EditorTool) -> CanvasHint? {
        let snap = Part(.shift, String(localized: "snap 45°"))
        let fromCentre = Part(.option, String(localized: "from centre"))
        return switch tool {
        case .select: CanvasHint(String(localized: "Click a mark to select it"))
        case .hand: CanvasHint(String(localized: "Drag to move around"))
        case .arrow: CanvasHint(String(localized: "Drag to draw an arrow"), [snap])
        case .line: CanvasHint(String(localized: "Drag to draw a line"), [snap])
        case .shape: CanvasHint(String(localized: "Drag to draw a shape"), [Part(.shift, String(localized: "equal sides")), fromCentre])
        case .pen: CanvasHint(String(localized: "Drag to draw freehand"))
        case .text: CanvasHint(String(localized: "Click to type"), [Part(nil, String(localized: "drag for a text box"))])
        case .note: CanvasHint(String(localized: "Drag to add a sticky note"))
        case .callout: CanvasHint(String(localized: "Press on something, then drag to where the words go"))
        case .highlight: CanvasHint(String(localized: "Drag over text"), [Part(.shift, String(localized: "straight line"))])
        case .spotlight: CanvasHint(String(localized: "Drag around what matters"), [fromCentre])
        case .redact: CanvasHint(String(localized: "Drag over private details"), [fromCentre])
        case .counter: CanvasHint(String(localized: "Click to add the next step"))
        case .crop: nil
        }
    }
}

public enum ZoomControl {
    public static func percent(_ zoom: CGFloat) -> Int {
        Int((zoom * 100).rounded())
    }

    public static func canZoomIn(_ zoom: CGFloat) -> Bool {
        Viewport.zoom(after: zoom) != zoom
    }

    public static func canZoomOut(_ zoom: CGFloat) -> Bool {
        Viewport.zoom(before: zoom) != zoom
    }
}
