import ShotCore
import SwiftUI

struct EditorRootView: View {
    @Bindable var model: EditorModel
    let canvas: EditorCanvasView
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            EditorTitleBar(model: model)
                .padding(.leading, GlassWindow.trafficLightsWidth)
                .padding(.trailing, 12)
                .frame(height: GlassWindow.titlebarHeight)
                .zIndex(1)
            Rectangle()
                .fill(ContrastAware(standard: Theme.hairline, increased: Theme.ink.opacity(0.6)))
                .frame(height: 1)
                .accessibilityHidden(true)
            HStack(spacing: 0) {
                CanvasHost(canvas: canvas)
                    .clipped()
                    .overlay(alignment: .bottom) { CanvasFoot(model: model, canvas: canvas) }
                    .overlay { StyleBarOverlay(model: model) }
                    .overlay { CropBarOverlay(model: model) }
                if model.showsStylePanel {
                    StylePanel(model: model)
                        .transition(reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity))
                }
                if model.showsLayers {
                    LayersPanel(
                        rows: model.layerRows,
                        frame: model.frameRow,
                        selection: Binding(get: { model.selectedIDs }, set: { model.selectLayers($0) }),
                        onMove: model.moveLayers,
                        onHide: { model.setHidden($1, $0) },
                        onLock: { model.setLocked($1, $0) },
                        onRename: model.renameLayer,
                        menuGroups: { model.menuGroups(for: $0, on: .layers) },
                        onMenu: { command, ids in
                            model.perform(command, on: ids)
                            if command == .cropImage {
                                canvas.window?.makeFirstResponder(canvas)
                            }
                        },
                        onDelete: model.deleteLayers,
                        onCropImage: { id in
                            model.cropImage(id)
                            canvas.window?.makeFirstResponder(canvas)
                        },
                        onSelectFrame: { byArrowKey in
                            if model.frameRow?.isSelected != true {
                                model.selectLayers([])
                                model.tool = .crop
                            }
                            if !byArrowKey {
                                canvas.window?.makeFirstResponder(canvas)
                            }
                        },
                        onHideFrame: model.setFrameCropHidden,
                        onDeleteFrame: model.deleteFrame,
                        onTool: { tool in
                            model.tool = tool
                            if tool == .crop {
                                canvas.window?.makeFirstResponder(canvas)
                            }
                        }
                    )
                    .transition(reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity))
                }
            }
        }
        .animation(Motion.animation(.panelArrive, reduceMotion: reduceMotion), value: model.showsStylePanel)
        .animation(Motion.animation(.panelArrive, reduceMotion: reduceMotion), value: model.showsLayers)
    }
}

enum EditorTitleBarMetrics {
    static let minimumWindowWidth: CGFloat = 1092
    static let nameMinWidth: CGFloat = 96
    static let tightNameMinWidth: CGFloat = 80
    static let nameMaxWidth: CGFloat = 190
    static let nameLeadingPadding: CGFloat = 8
    static let spacing: CGFloat = 12
    static let tightSpacing: CGFloat = 8
}

private struct EditorTitleBar: View {
    @Bindable var model: EditorModel

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(compactCanvas: false)
            row(compactCanvas: true)
            row(compactCanvas: true, tight: true)
            row(compactCanvas: true, compactShare: true, tight: true)
        }
    }

    private func nameMinWidth(tight: Bool) -> CGFloat {
        tight ? EditorTitleBarMetrics.tightNameMinWidth : EditorTitleBarMetrics.nameMinWidth
    }

    private func row(compactCanvas: Bool, compactShare: Bool = false, tight: Bool = false) -> some View {
        HStack(spacing: tight ? EditorTitleBarMetrics.tightSpacing : EditorTitleBarMetrics.spacing) {
            VStack(alignment: .leading, spacing: 0) {
                Text(model.fileURL.lastPathComponent)
                    .font(Theme.label)
                    .foregroundStyle(Theme.ink)
                    .truncationMode(FileNaming.endsWithTimestamp(model.fileURL.lastPathComponent) ? .head : .middle)
                subtitle
                    .font(Theme.caption)
                    .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
                    .monospacedDigit()
            }
            .lineLimit(1)
            .frame(minWidth: nameMinWidth(tight: tight), idealWidth: nameMinWidth(tight: tight), maxWidth: EditorTitleBarMetrics.nameMaxWidth, alignment: .leading)
            .padding(.leading, EditorTitleBarMetrics.nameLeadingPadding)
            .layoutPriority(1)
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            EditorToolGroup(model: model)
            Spacer(minLength: 0)
            actions(compactCanvas: compactCanvas, compactShare: compactShare)
        }
        .environment(\.tightToolbar, tight)
    }

    private var size: String { EditorToolbarLayout.sizeLabel(model.document.exportSize) }

    private var subtitle: Text {
        model.isDirty ? Text("Edited · \(size)") : Text(verbatim: size)
    }

    private func actions(compactCanvas: Bool, compactShare: Bool) -> some View {
        HStack(spacing: 4) {
            Tile(selected: false, help: "Undo", key: "⌘Z", detail: "Redo with ⇧⌘Z.", isEnabled: model.history.canUndo) {
                model.undo()
            } label: {
                Image(systemName: "arrow.uturn.backward").font(Theme.toolIcon)
            }
            CanvasMenu(model: model, compact: compactCanvas)
            Tile(
                selected: model.showsStylePanel, help: "Style",
                detail: "Shows a panel beside the canvas for the screenshot's background, padding, size, shadow and corners, or the selected image's, shape's or text's shadow and border."
            ) {
                model.toggleStylePanel()
            } label: {
                Image(systemName: "paintpalette").font(Theme.toolIcon)
            }
            Tile(selected: model.showsLayers, help: "Layers", key: "⌘L", detail: "Shows every mark and image in a list beside the canvas.") {
                model.toggleLayers()
            } label: {
                Image(systemName: "sidebar.right").font(Theme.toolIcon)
            }
            Rectangle()
                .fill(Theme.controlEdge)
                .frame(width: 1, height: 20)
                .padding(.horizontal, 6)
                .accessibilityHidden(true)
            ShareMenu(model: model, compact: compactShare)
            Button { Task { await model.save() } } label: {
                ConfirmableLabel(confirmation: model.confirmations.on(.save)) { Text("Save") }
            }
            .buttonStyle(ThemeButtonStyle())
            .confirmationFeedback(model.confirmations.on(.save))
            .themeTip("Save", key: "⌘S", detail: "Saves your changes and copies the image.")
            .padding(.leading, 4)
            Button { Task { await model.copy() } } label: {
                ConfirmableLabel(confirmation: model.confirmations.on(.copy)) { Text("Copy") }
            }
            .buttonStyle(ThemeButtonStyle(model.tool == .crop ? .secondary : .main))
            .confirmationFeedback(model.confirmations.on(.copy))
            .themeTip("Copy", key: "⌘C", detail: "Copies the image with your changes, ready to paste.")
            .padding(.leading, 4)
        }
        .fixedSize()
    }
}

private struct CanvasMenu: View {
    @Bindable var model: EditorModel
    let compact: Bool

    var body: some View {
        ThemeDropdown(title: "Canvas", entries: [
            .item("Fit to Content") { model.fitToContent() },
            .item("Trim to Image", enabled: model.document.canTrimToImage) { model.trimToImage() },
            .divider,
            .item("Background…") { model.showStylePanel() },
        ]) {
            if compact {
                Image(systemName: "rectangle.dashed").font(Theme.toolIcon)
            } else {
                HStack(spacing: 5) {
                    Text("Canvas")
                        .font(.scaled(12))
                        .foregroundStyle(ContrastAware(standard: Self.labelColor, increased: Theme.ink))
                    Image(systemName: "chevron.down")
                        .font(.scaled(9, weight: .bold))
                        .foregroundStyle(ContrastAware(standard: Theme.secondaryText, increased: Theme.ink))
                }
            }
        }
        .buttonStyle(ThemeButtonStyle(.toolbar))
        .fixedSize()
        .themeTip("Canvas", detail: "Fit the canvas to what's on it, trim it to the image, or choose its background in the Style panel.")
    }

    private static let labelColor = Color(light: Color(hex: 0x16161A).opacity(0.85), dark: Color(hex: 0xEDEBE6).opacity(0.85))
}

private struct ShareMenu: View {
    let model: EditorModel
    let compact: Bool
    @State private var anchor = ShareAnchor()

    var body: some View {
        ThemeDropdown(title: "Share", entries: entries) {
            ConfirmableLabel(confirmation: model.confirmations.on(.share)) {
                if compact {
                    Image(systemName: "square.and.arrow.up").font(Theme.toolIcon)
                } else {
                    HStack(spacing: 6) {
                        Text("Share")
                        Image(systemName: "chevron.down")
                            .font(.scaled(9, weight: .bold))
                            .foregroundStyle(ContrastAware(standard: Theme.secondaryText, increased: Theme.ink))
                    }
                }
            }
        }
        .buttonStyle(ThemeButtonStyle(compact ? .toolbar : .secondary))
        .confirmationFeedback(model.confirmations.on(.share))
        .fixedSize()
        .background(ViewAnchor { anchor.view = $0 })
        .themeTip("Share", detail: "Send the image by AirDrop, Messages, email or another app, copy the file's path, save a copy, show it in Finder or pin it to your screen.")
    }

    private var entries: [ThemeMenuEntry] {
        EditorShareAction.allCases.flatMap { action -> [ThemeMenuEntry] in
            let item = ThemeMenuEntry.item(action.title, symbol: action.symbol) {
                Task { await model.share(action, from: anchor.view) }
            }
            .shown(when: { ImageSharer.canUse(action.service, for: model.savedFile) })
            return action.startsSection ? [.divider, item] : [item]
        }
    }
}

@MainActor
private final class ShareAnchor {
    weak var view: NSView?
}

private extension EditorShareAction {
    var title: String {
        switch self {
        case .airDrop: String(localized: "AirDrop…")
        case .messages: String(localized: "Messages…")
        case .email: String(localized: "Email…")
        case .more: String(localized: "More…")
        case .copyPath: String(localized: "Copy Path")
        case .saveAs: String(localized: "Save As…")
        case .showInFinder: String(localized: "Show in Finder")
        case .pin: String(localized: "Pin to Screen")
        }
    }

    var symbol: String {
        switch self {
        case .airDrop: "dot.radiowaves.left.and.right"
        case .messages: "message"
        case .email: "envelope"
        case .more: "square.and.arrow.up"
        case .copyPath: "doc.on.clipboard"
        case .saveAs: "square.and.arrow.down"
        case .showInFinder: "folder"
        case .pin: "pin"
        }
    }
}

private struct CanvasHost: NSViewRepresentable {
    let canvas: EditorCanvasView

    func makeNSView(context: Context) -> EditorCanvasContainer { EditorCanvasContainer(canvas: canvas) }
    func updateNSView(_ nsView: EditorCanvasContainer, context: Context) {}
}
