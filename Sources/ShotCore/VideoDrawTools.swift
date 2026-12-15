import Foundation

public enum VideoDrawTools {
    public enum Button: Hashable, Sendable {
        case tool(EditorTool)
        case addImage
        case addSticker
        case cropVideo
    }

    public static let drawing: [Button] = EditorToolbarLayout.drawingTools.map(Button.tool) + [.addImage, .addSticker]

    public static let afterDivider: [Button] = [.cropVideo]

    public static var all: [Button] { drawing + afterDivider }

    public static func key(for button: Button) -> String? {
        button == .cropVideo ? "C" : nil
    }

    public static func selected(tool: EditorTool?, cropping: Bool) -> Button? {
        if cropping {
            return .cropVideo
        }
        guard let tool, all.contains(.tool(tool)) else {
            return nil
        }
        return .tool(tool)
    }
}
