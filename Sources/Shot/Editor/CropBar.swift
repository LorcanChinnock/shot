import ShotCore
import SwiftUI

@MainActor
protocol CropBarEditing: AnyObject, Observable {
    var showsCropBar: Bool { get }
    var cropBarFoot: CGSize { get }
    var cropBarClearance: CGFloat { get set }
    var cropAspect: CropAspect { get }
    func chooseCropAspect(_ aspect: CropAspect)
    var cropKeptSize: CGSize { get }
    var canResetCrop: Bool { get }
    func resetCrop()
    func cancelCrop()
    func applyCrop()
    var cropBarName: LocalizedStringResource { get }
    var cropResetDetail: LocalizedStringResource { get }
    var cropApplyDetail: LocalizedStringResource { get }
}

struct CropBarOverlay<Model: CropBarEditing>: View {
    let model: Model
    @State private var barSize: CGSize = .zero
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            if model.showsCropBar {
                let origin = CropBar.origin(bar: barSize, in: proxy.size, foot: model.cropBarFoot, inset: CanvasFoot.inset)
                CropBarView(model: model)
                    .fixedSize()
                    .onGeometryChange(for: CGSize.self, of: \.size) { barSize = $0 }
                    .opacity(barSize == .zero ? 0 : 1)
                    .offset(x: origin.x, y: origin.y)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 8)))
                    .onChange(of: CropBar.clearance(origin: origin, in: proxy.size), initial: true) { _, clearance in
                        model.cropBarClearance = barSize == .zero ? 0 : clearance
                    }
            }
        }
        .animation(Motion.animation(.panelArrive, reduceMotion: reduceMotion), value: model.showsCropBar)
        .onChange(of: model.showsCropBar) {
            if !model.showsCropBar {
                model.cropBarClearance = 0
            }
        }
    }
}

private struct CropBarView<Model: CropBarEditing>: View {
    let model: Model
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.group, style: .circular)
        HStack(spacing: 10) {
            Text("Aspect")
                .font(.scaled(12, weight: .semibold))
                .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
                .accessibilityHidden(true)
            ThemeSegmented(
                selection: Binding(get: { model.cropAspect }, set: { model.chooseCropAspect($0) }),
                options: CropAspect.allCases.map { ($0, $0.label) }
            )
            .accessibilityLabel(Text("Aspect"))
            size
            Button("Reset") { model.resetCrop() }
                .buttonStyle(ThemeButtonStyle(.plain))
                .disabled(!model.canResetCrop)
                .themeTip("Reset", key: "⌫", detail: model.cropResetDetail)
            Rectangle()
                .fill(Theme.controlEdge)
                .frame(width: 1, height: 18)
                .accessibilityHidden(true)
            Button("Cancel") { model.cancelCrop() }
                .buttonStyle(ThemeButtonStyle(.secondary))
                .themeTip("Cancel", key: "esc", detail: "Leaves crop mode and keeps the crop as it was.")
            Button {
                model.applyCrop()
            } label: {
                HStack(spacing: 5) {
                    Text("Crop")
                    Text(verbatim: "↩").accessibilityHidden(true)
                }
            }
            .buttonStyle(ThemeButtonStyle(.main))
            .accessibilityLabel(Text("Crop"))
            .themeTip("Crop", key: "↩", detail: model.cropApplyDetail)
        }
        .padding(.vertical, 6)
        .padding(.leading, 12)
        .padding(.trailing, 7)
        .depth(.float, fill: solid ? AnyShapeStyle(Theme.group) : AnyShapeStyle(cropBarFill), radius: Theme.Radius.group)
        .overlay {
            if contrast == .increased {
                Color.clear.inkBorder(shape, width: 1, color: Theme.ink.opacity(0.6))
            }
        }
        .contentShape(shape)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(model.cropBarName))
    }

    private var size: some View {
        let kept = model.cropKeptSize
        let width = Int(kept.width.rounded()).formatted()
        let height = Int(kept.height.rounded()).formatted()
        return Text(verbatim: EditorToolbarLayout.sizeLabel(kept))
            .font(.scaled(11.5, weight: .bold, design: .monospaced, tabular: true))
            .foregroundStyle(ContrastAware(standard: Theme.ink.opacity(0.85), increased: Theme.ink))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Crop size"))
            .accessibilityValue(Text("\(width) by \(height) pixels"))
    }


    private var solid: Bool { contrast == .increased || reduceTransparency }
}

private let cropBarFill = Color(light: .white.opacity(0.96), dark: Color(hex: 0x2C2C30).opacity(0.96))

extension EditorModel: CropBarEditing {
    var showsCropBar: Bool { tool == .crop && cropDraft != nil }
    var cropBarFoot: CGSize { canvasFootLeading }
    var cropBarName: LocalizedStringResource { "Crop" }
    var cropResetDetail: LocalizedStringResource { "Takes the crop off, so the whole image is kept." }
    var cropApplyDetail: LocalizedStringResource { "Keeps what's inside the crop. Picking another tool, Copy or Save does too, and Undo takes it back." }
}
