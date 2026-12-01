import AppKit
import ShotCore
import SwiftUI

struct CanvasFoot: View {
    @Bindable var model: EditorModel
    let canvas: EditorCanvasView
    @State private var isHintFresh = true
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    static let inset: CGFloat = 16

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            CanvasZoomControl(model: model, canvas: canvas)
                .onGeometryChange(for: CGSize.self, of: \.size) { model.canvasFootLeading = $0 }
                .opacity(model.isCanvasDragging ? 0 : 1)
                .allowsHitTesting(!model.isCanvasDragging)
                .animation(Motion.leave, value: model.isCanvasDragging)
            Spacer(minLength: 12)
            if let hint = model.canvasHint {
                CanvasHintPill(hint: hint)
                    .layoutPriority(-1)
                    .opacity(showsHint ? 1 : 0)
                    .allowsHitTesting(false)
                    .animation(Motion.leave, value: showsHint)
                    .task(id: hint) {
                        isHintFresh = true
                        try? await Task.sleep(for: CanvasHint.showsFor)
                        if !Task.isCancelled {
                            isHintFresh = false
                        }
                    }
            }
        }
        .padding(Self.inset)
        .onGeometryChange(for: CGFloat.self, of: \.size.height) { model.canvasFootHeight = $0 }
    }

    private var showsHint: Bool {
        CanvasHint.isShown(isFresh: isHintFresh, isDragging: model.isCanvasDragging, voiceOver: voiceOver)
    }
}

private struct CanvasPillSurface: ViewModifier {
    var lifted = true
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.group, style: .circular)
        let dark = scheme == .dark
        content
            .background(solid ? AnyShapeStyle(Theme.group) : AnyShapeStyle(Self.fill), in: shape)
            .overlay {
                if contrast == .increased {
                    Color.clear.inkBorder(shape, width: 1, color: Theme.ink.opacity(0.6))
                } else {
                    shape.strokeBorder(dark ? Color.white.opacity(0.12) : Color(hex: 0x16161A).opacity(0.1), lineWidth: dark ? 0.5 : 1)
                }
            }
            .shadow(color: lifted ? (dark ? .black.opacity(0.3) : Color(hex: 0x16161A).opacity(0.08)) : .clear, radius: 4, y: 2)
    }

    private static let fill = Color(light: .white.opacity(0.9), dark: Color(hex: 0x2C2C30).opacity(0.92))

    private var solid: Bool { contrast == .increased || reduceTransparency }
}

private struct CanvasPill<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 2) { content }
            .padding(3)
            .modifier(CanvasPillSurface())
    }
}

private struct CanvasZoomControl: View {
    @Bindable var model: EditorModel
    let canvas: EditorCanvasView

    var body: some View {
        CanvasPill {
            Button { canvas.zoomOut() } label: {
                Image(systemName: "minus").font(.scaled(12, weight: .semibold))
            }
            .buttonStyle(ThemeButtonStyle(.toolbar))
            .disabled(!ZoomControl.canZoomOut(model.zoom))
            .themeTip("Zoom Out", key: "⌘−")
            .accessibilityLabel(Text("Zoom Out"))
            ThemeDropdown(title: "Zoom", entries: [
                .item("Zoom In", shortcut: "⌘+") { canvas.zoomIn() },
                .item("Zoom Out", shortcut: "⌘−") { canvas.zoomOut() },
                .divider,
                .item("Zoom to Fit", shortcut: "⌘0") { canvas.zoomToFit() },
                .item("Actual Size", shortcut: "⌘1") { canvas.zoomToActualSize() },
            ]) {
                Text("\(ZoomControl.percent(model.zoom))%")
                    .font(.scaled(12, tabular: true))
                    .foregroundStyle(Theme.ink)
                    .frame(minWidth: 44)
            }
            .buttonStyle(ThemeButtonStyle(.toolbar))
            .accessibilityValue(Text("\(ZoomControl.percent(model.zoom))%"))
            .themeTip("Zoom", detail: "Pinch, or scroll with ⌘ held, to zoom. Scroll, Space-drag or press H to move around. Actual Size is ⌘1.")
            Button { canvas.zoomIn() } label: {
                Image(systemName: "plus").font(.scaled(12, weight: .semibold))
            }
            .buttonStyle(ThemeButtonStyle(.toolbar))
            .disabled(!ZoomControl.canZoomIn(model.zoom))
            .themeTip("Zoom In", key: "⌘+")
            .accessibilityLabel(Text("Zoom In"))
            Button("Fit") { canvas.zoomToFit() }
                .buttonStyle(ThemeButtonStyle(.toolbar))
                .themeTip("Zoom to Fit", key: "⌘0")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Zoom"))
    }
}

private struct CanvasHintPill: View {
    let hint: CanvasHint
    @Environment(\.textSize) private var textSize
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Text(attributed)
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.vertical, 5)
            .padding(.horizontal, 10)
            .modifier(CanvasPillSurface(lifted: false))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: hint.spoken))
            .onChange(of: hint.spoken) {
                AccessibilityNotification.Announcement(hint.spoken).post()
            }
    }

    private var increased: Bool { contrast == .increased }

    private var attributed: AttributedString {
        let textFont = ScaledFont.scaled(12).resolved(textSize)
        let keyFont = ScaledFont.scaled(11, design: .monospaced).resolved(textSize)
        func run(_ string: String, font: Font, color: Color) -> AttributedString {
            var run = AttributedString(string)
            run.font = font
            run.foregroundColor = color
            return run
        }
        let text = increased ? Theme.ink : Theme.secondaryText
        let key = increased ? Theme.ink : Self.keyColor
        var result = run(hint.lead, font: textFont, color: text)
        for part in hint.parts {
            result += run(" · ", font: textFont, color: text)
            for (index, partKey) in part.keys.enumerated() {
                if index > 0 {
                    result += run(" \(CanvasHint.either) ", font: textFont, color: text)
                }
                result += run(partKey.symbol, font: keyFont, color: key)
            }
            if !part.keys.isEmpty {
                result += run(" ", font: textFont, color: text)
            }
            result += run(part.action, font: textFont, color: text)
        }
        return result
    }

    private static let keyColor = Color(light: Color(hex: 0x55545A), dark: Color(hex: 0xEDEBE6))
}

final class EditorCanvasContainer: NSView {
    private let backdrop = EditorCanvasBackdrop()
    private let canvas: EditorCanvasView

    init(canvas: EditorCanvasView) {
        self.canvas = canvas
        super.init(frame: .zero)
        addSubview(backdrop)
        addSubview(canvas)
        canvas.onImageRectChange = { [weak self] rect in
            guard let self else {
                return
            }
            backdrop.imageRect = backdrop.convert(rect, from: self.canvas)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func layout() {
        super.layout()
        backdrop.frame = bounds
        canvas.frame = bounds
    }
}

private final class EditorCanvasBackdrop: NSView {
    var imageRect: CGRect = .null {
        didSet {
            if imageRect != oldValue {
                updateShadow()
            }
        }
    }

    private let shadowLayer = CALayer()
    private let shadowMask = CAShapeLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        shadowMask.fillRule = .evenOdd
        shadowLayer.mask = shadowMask
        layer?.addSublayer(shadowLayer)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    private var isDark: Bool { effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
        updateShadow()
    }

    override func layout() {
        super.layout()
        updateShadow()
    }

    override func draw(_ dirtyRect: NSRect) {
        let dark = isDark
        (dark ? Self.darkFill : Self.lightFill).setFill()
        dirtyRect.fill()
        (dark ? Self.darkDots : Self.lightDots).setFill()
        dirtyRect.fill()
    }

    private func updateShadow() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        shadowLayer.frame = bounds
        shadowMask.frame = bounds
        if imageRect.isNull || imageRect.isEmpty {
            shadowLayer.shadowPath = nil
            shadowLayer.shadowOpacity = 0
        } else {
            let dark = isDark
            shadowLayer.shadowPath = CGPath(rect: imageRect, transform: nil)
            shadowLayer.shadowColor = dark ? NSColor.black.cgColor : Theme.inkNS.cgColor
            shadowLayer.shadowOpacity = dark ? 0.5 : 0.16
            shadowLayer.shadowRadius = 20
            shadowLayer.shadowOffset = CGSize(width: 0, height: -18)
            let mask = CGMutablePath()
            mask.addRect(bounds.insetBy(dx: -60, dy: -60))
            mask.addRect(imageRect)
            shadowMask.path = mask
        }
        CATransaction.commit()
    }

    private static let lightFill = NSColor(srgbRed: 0xEC / 255, green: 0xEA / 255, blue: 0xE5 / 255, alpha: 1)
    private static let darkFill = NSColor(srgbRed: 0x15 / 255, green: 0x15 / 255, blue: 0x17 / 255, alpha: 1)
    private static let lightDots = dots(Theme.inkNS.withAlphaComponent(0.08))
    private static let darkDots = dots(NSColor.white.withAlphaComponent(0.07))

    private static func dots(_ color: NSColor) -> NSColor {
        NSColor(patternImage: NSImage(size: NSSize(width: 16, height: 16), flipped: false) { _ in
            color.setFill()
            NSBezierPath(ovalIn: NSRect(x: 7, y: 7, width: 2, height: 2)).fill()
            return true
        })
    }
}
