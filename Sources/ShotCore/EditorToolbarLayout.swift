import CoreGraphics
import Foundation

public enum EditorToolbarLayout {
    public static let drawingTools: [EditorTool] = [.select, .arrow, .line, .shape, .pen, .text, .note, .callout, .highlight, .spotlight, .redact, .counter]

    public static let afterDivider: [EditorTool] = [.crop]

    public static var groupedTools: [EditorTool] { drawingTools + afterDivider }

    public static let stickerKey: Character = "e"

    public static func opensStickers(_ characters: String?) -> Bool {
        characters?.lowercased() == String(stickerKey)
    }

    public static func selectedButton(for tool: EditorTool) -> EditorTool? {
        groupedTools.contains(tool) ? tool : nil
    }

    public static func sizeLabel(_ size: CGSize, locale: Locale = .current) -> String {
        let style = IntegerFormatStyle<Int>(locale: locale).grouping(.automatic)
        let width = Int(size.width.rounded()).formatted(style)
        let height = Int(size.height.rounded()).formatted(style)
        return "\(width) × \(height)"
    }
}

public enum EditorShareAction: CaseIterable, Sendable {
    case copyImage, copyPath, saveAs, showInFinder, pin

    public var startsSection: Bool { self == .saveAs }

    public var shortcut: String? { self == .copyImage ? "⌘C" : nil }

    public func savesFirst(isDirty: Bool) -> Bool {
        isDirty && (self == .copyPath || self == .showInFinder)
    }
}
