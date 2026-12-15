import AppKit
import ShotCore
import SwiftUI

struct VideoStyleBar: View {
    @Bindable var model: VideoEditorModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var content: StyleBarContent? {
        guard let tool = model.annotationTool, !model.isCropping else {
            return nil
        }
        return StyleBarContent.content(
            showsStyle: model.showsStyle, tool: tool, showsRedaction: model.paletteRedaction != nil, showsSpotlight: model.paletteSpotlight != nil,
            showsSticker: model.paletteSticker != nil
        )
    }

    var body: some View {
        ZStack {
            if let content {
                StyleBar(model: model, content: content)
                    .fixedSize()
                    .padding(.top, StyleBarPlacement.inset)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .animation(Motion.animation(.panelArrive, reduceMotion: reduceMotion), value: content)
    }
}

struct DrawToolColumn: View {
    @Bindable var model: VideoEditorModel
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var toolSlide

    var body: some View {
        ViewThatFits(in: .vertical) {
            panel { buttons }
            panel {
                ScrollView(.vertical, showsIndicators: false) { buttons }
            }
        }
        .padding(.vertical, columnInset)
    }

    private var buttons: some View {
        VStack(spacing: 2) {
            ForEach(VideoDrawTools.drawing, id: \.self) { tile($0) }
            Rectangle()
                .fill(Theme.controlEdge)
                .frame(width: 18, height: 1)
                .padding(.vertical, 3)
                .accessibilityHidden(true)
            ForEach(VideoDrawTools.afterDivider, id: \.self) { tile($0) }
        }
        .slidingToolSelection(toolSlide, selected: VideoDrawTools.selected(tool: model.annotationTool, cropping: model.isCropping), reduceMotion: reduceMotion)
    }

    private func panel(@ViewBuilder _ content: () -> some View) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.group, style: .circular)
        return content()
            .padding(4)
            .fixedSize(horizontal: true, vertical: false)
            .depth(.float, fill: solid ? AnyShapeStyle(Theme.group) : AnyShapeStyle(columnFill), radius: Theme.Radius.group)
            .overlay {
                if contrast == .increased {
                    Color.clear.inkBorder(shape, width: 1, color: Theme.ink.opacity(0.6))
                }
            }
            .contentShape(shape)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("Draw tools"))
    }

    private func tile(_ button: VideoDrawTools.Button) -> some View {
        let selected = VideoDrawTools.selected(tool: model.annotationTool, cropping: model.isCropping) == button
        let key = VideoDrawTools.key(for: button)
        return Group {
            switch button {
            case let .tool(tool):
                Tile(selected: selected, tool: true, help: tool.title, key: key, detail: tool.summary) {
                    model.pickDrawTool(tool)
                } label: {
                    icon(tool.symbol)
                }
            case .addImage:
                Tile(selected: false, tool: true, help: "Add an image", key: key, detail: "Shows a picture over the video, such as a logo.") {
                    pickImage()
                } label: {
                    icon("photo.badge.plus")
                }
            case .addSticker:
                Tile(selected: model.showsStickerPicker, tool: true, help: "Sticker", key: key, detail: "Shows one of Shot's stickers or an emoji over the video, popping in at the playhead.") {
                    if model.showsStickerPicker {
                        model.showsStickerPicker = false
                    } else {
                        model.openStickerPicker()
                    }
                } label: {
                    icon("face.smiling")
                }
                .popover(isPresented: $model.showsStickerPicker, arrowEdge: .trailing) {
                    StickerPicker(recents: model.recentStickers, place: { model.placeSticker($0, keepsPickerOpen: $1) }, showAllEmoji: nil)
                }
            case .cropVideo:
                Tile(selected: selected, tool: true, help: "Crop video", key: key, detail: "Crops the selected clip's picture, or the whole frame when nothing is selected.") {
                    if model.isCropping {
                        model.cancelCrop()
                    } else {
                        model.cropFromDrawTools()
                    }
                } label: {
                    icon("crop")
                }
            }
        }
    }

    private func icon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(Theme.toolIcon)
            .frame(minWidth: 18, minHeight: 20)
    }

    private var solid: Bool { contrast == .increased || reduceTransparency }

    private func pickImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.message = String(localized: "Choose an image to show over the video")
        if panel.runModal() == .OK, let url = panel.url {
            model.addImage(from: url)
        }
    }
}

private let columnInset: CGFloat = 12

private let columnFill = Color(light: .white.opacity(0.97), dark: Color(hex: 0x2C2C30).opacity(0.92))

extension VideoEditorModel: StyleBarEditing {}
