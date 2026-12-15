import ShotCore
import SwiftUI

struct EditorToolGroup: View {
    @Bindable var model: EditorModel
    @Namespace private var toolSlide
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 1) {
            ForEach(EditorToolbarLayout.drawingTools) { toolTile($0) }
            Rectangle()
                .fill(Theme.controlEdge)
                .frame(width: 1, height: 18)
                .padding(.horizontal, 4)
                .accessibilityHidden(true)
            Tile(selected: model.showsImagePicker, help: "Add an image", key: "⇧⌘I", detail: "Place a recent capture or an image file beside your screenshot") {
                model.showsImagePicker.toggle()
            } label: {
                Image(systemName: "photo.badge.plus").font(Theme.toolIcon)
            }
            .popover(isPresented: $model.showsImagePicker, arrowEdge: .bottom) {
                ImagePicker(excluding: model.fileURL) { urls in
                    model.showsImagePicker = false
                    model.addImageFiles(urls)
                }
                .environment(\.tightToolbar, false)
            }
            Tile(
                selected: model.showsStickerPicker, help: "Sticker", key: String(EditorToolbarLayout.stickerKey).uppercased(),
                detail: "Place one of Shot's stickers or an emoji"
            ) {
                if model.showsStickerPicker {
                    model.showsStickerPicker = false
                } else {
                    model.openStickerPicker()
                }
            } label: {
                Image(systemName: "face.smiling").font(Theme.toolIcon)
            }
            .popover(isPresented: $model.showsStickerPicker, arrowEdge: .bottom) {
                StickerPicker(recents: model.recentStickers) { source, shift in
                    model.placeSticker(source, keepsPickerOpen: shift)
                } showAllEmoji: {
                    model.showAllEmoji()
                }
                .environment(\.tightToolbar, false)
            }
            ForEach(EditorToolbarLayout.afterDivider) { toolTile($0) }
        }
        .padding(3)
        .background(Theme.fieldFill, in: RoundedRectangle(cornerRadius: Theme.Radius.group, style: .circular))
        .fixedSize()
        .slidingToolSelection(toolSlide, selected: EditorToolbarLayout.selectedButton(for: model.tool), reduceMotion: reduceMotion)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Tools"))
    }

    private func toolTile(_ tool: EditorTool) -> some View {
        Tile(selected: EditorToolbarLayout.selectedButton(for: model.tool) == tool, tool: true, help: tool.title, key: String(tool.key).uppercased(), detail: tool.summary) {
            model.tool = tool
        } label: {
            Image(systemName: tool.symbol).font(Theme.toolIcon)
        }
    }
}

enum PresetColorNames {
    static let all = StyleBarSwatches.strong.map(\.name)
}

enum WidthOptions {
    static let sizeNames = [String(localized: "Small"), String(localized: "Medium"), String(localized: "Large")]
}

extension TextAlign {
    var textAlignment: NSTextAlignment {
        switch self {
        case .left: .left
        case .center: .center
        case .right: .right
        }
    }
}

extension CropAspect {
    var label: String {
        switch self {
        case .free: String(localized: "Free")
        case .square: "1:1"
        case .fourThree: "4:3"
        case .sixteenNine: "16:9"
        }
    }
}

extension RGBA {
    init(_ color: NSColor) {
        let c = color.usingColorSpace(.sRGB) ?? .black
        self.init(c.redComponent, c.greenComponent, c.blueComponent, c.alphaComponent)
    }

    var swiftUIColor: Color { Color(.sRGB, red: r, green: g, blue: b, opacity: a) }
}
