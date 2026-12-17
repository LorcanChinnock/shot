import ShotCore
import SwiftUI

@MainActor
protocol StyleEditing: AnyObject, Observable {
    var targetStyleKind: StyleKind? { get }
    var targetHasTransparency: Bool { get }
    var targetHasWindowShadow: Bool { get }
    var targetStyle: ObjectStyle { get }
    var targetCornerRadius: CGFloat { get }
    var scale: CGFloat { get }
    var stylePreview: ObjectStyle? { get set }
    var lastBorderColor: RGBA? { get }
    func newBorder(_ kind: Border.Kind) -> Border
    func setTargetStyle(_ style: ObjectStyle)
    func setShadowElevation(_ points: CGFloat)
    func setShadowOpacity(_ opacity: CGFloat)
    func setBorderWidth(_ points: CGFloat)
    func setBorderColor(_ color: RGBA)
    func pickBorderColor(_ color: RGBA)
    func setTargetCornerRadius(_ points: CGFloat)
    func resetTargetStyle()
    func setDraggingStyle(_ dragging: Bool)
    var newCaptureStyle: Binding<Bool>? { get }
    var newCapturesHaveOtherStyle: Bool { get }
    func beginColorPick()
}

extension StyleEditing {
    var targetHasWindowShadow: Bool { false }
    var newCaptureStyle: Binding<Bool>? { nil }
    var newCapturesHaveOtherStyle: Bool { false }

    @MainActor func previewStyleOfHoveredTile(_ style: ObjectStyle) {
        stylePreview = style
    }

    @MainActor func endPreviewUnlessAnotherTileTookOver(_ style: ObjectStyle) {
        if stylePreview == style {
            stylePreview = nil
        }
    }
}

@MainActor
enum StyleClipboard {
    static var copied: CopiedStyle?
}

extension EditorModel: StyleEditing {
    var newCaptureStyle: Binding<Bool>? {
        Binding(get: { self.usesStyleForNewCaptures }, set: { self.setUsesStyleForNewCaptures($0) })
    }
}

extension Border.Kind {
    var title: String {
        switch self {
        case .hairline: String(localized: "Hairline")
        case .solid: String(localized: "border.solid", defaultValue: "Solid")
        case .outline: String(localized: "Outline")
        }
    }
}

struct StylePresetSwatch: View {
    var shadow: ShadowPreset?
    var border: Border.Kind?

    var body: some View {
        let card = RoundedRectangle(cornerRadius: Theme.Radius.tiny, style: .circular)
        if border == .outline {
            Circle().fill(Theme.sky)
                .padding(3)
                .background(Circle().fill(.white))
                .overlay(Circle().stroke(Theme.line.opacity(0.45), lineWidth: 1))
                .frame(width: 16, height: 16)
        } else {
            card.fill(.white)
                .overlay {
                    switch border {
                    case .hairline: card.stroke(Theme.line.opacity(0.45), lineWidth: 1)
                    case .solid: card.stroke(Theme.sky, lineWidth: 3)
                    case .outline, nil: EmptyView()
                    }
                }
                .shadow(color: color, radius: radius, y: offset)
        }
    }

    private var color: Color {
        switch shadow {
        case nil: .clear
        case .glow: Theme.sky
        case .contact: .black.opacity(0.45)
        case .soft, .float: .black.opacity(0.3)
        }
    }

    private var radius: CGFloat {
        switch shadow {
        case nil: 0
        case .contact: 1
        case .soft: 2.5
        case .float, .glow: 4
        }
    }

    private var offset: CGFloat {
        switch shadow {
        case nil, .glow: 0
        case .contact: 1
        case .soft: 2
        case .float: 4
        }
    }
}
