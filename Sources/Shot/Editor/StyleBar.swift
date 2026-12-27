import ShotCore
import SwiftUI

struct StyleBarOverlay: View {
    @Bindable var model: EditorModel
    @State private var barSize: CGSize = .zero
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var content: StyleBarContent? { model.isCanvasDragging ? nil : model.styleBarContent }

    var body: some View {
        GeometryReader { proxy in
            if let content {
                let origin = StyleBarPlacement.origin(
                    bar: barSize, mark: model.styleBarMark, in: proxy.size, bottom: model.canvasFootHeight
                )
                StyleBar(model: model, content: content)
                    .fixedSize()
                    .onGeometryChange(for: CGSize.self, of: \.size) { barSize = $0 }
                    .onGeometryChange(for: CGFloat.self, of: \.size.height) { model.styleBarClearance = max(model.styleBarClearance, $0) }
                    .opacity(barSize == .zero ? 0 : 1)
                    .offset(x: origin.x, y: origin.y)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .animation(Motion.animation(.panelArrive, reduceMotion: reduceMotion), value: content)
    }
}

@MainActor
protocol StyleBarEditing: AnyObject, Observable {
    var sizesText: Bool { get }
    var paletteColorRow: StyleBarColorRow? { get }
    var paletteControls: [StyleBarControl] { get }
    var paletteColor: RGBA { get set }
    var paletteFinish: ShapeFinish? { get }
    func setFinish(_ finish: ShapeFinish)
    var paletteShownSize: CGFloat? { get }
    var paletteSizeChoices: [CGFloat] { get }
    func setShownSize(_ size: CGFloat)
    func stepLineWidth(by steps: Int)
    var paletteLineDash: LineDash? { get }
    func setLineDash(_ dash: LineDash)
    var paletteShape: BoxShape? { get }
    func setShape(_ shape: BoxShape)
    var palettePenLine: PenLine? { get }
    func setPenLine(_ penLine: PenLine)
    var paletteGlow: Bool? { get }
    func setGlow(_ on: Bool)
    var paletteOffersCalloutOutline: Bool { get }
    var paletteCalloutOutline: RGBA? { get }
    func setCalloutOutline(_ outline: RGBA?)
    var paletteRedaction: Redaction? { get }
    func setRedaction(_ redaction: Redaction)
    var paletteRedactionAmount: CGFloat { get }
    func setRedactionAmount(_ amount: CGFloat)
    var paletteSpotlight: SpotlightStyle? { get }
    func setSpotlightShape(_ shape: BoxShape)
    func setSpotlightLook(effect: SpotlightStyle.Effect, strength: Double)
    func setSpotlightSoftEdge(_ softEdge: Double)
    var paletteAlignment: TextAlign? { get }
    func setAlignment(_ alignment: TextAlign)
    var paletteVerticalAlignment: VerticalTextAlign? { get }
    func setVerticalAlignment(_ alignment: VerticalTextAlign)
    var lastCustom: RGBA? { get }
    func pickCustom(_ color: RGBA)
    func beginColorPick()
    var canResetToolOptions: Bool { get }
    func resetToolOptions()
    func setDraggingStyle(_ dragging: Bool)
    var paletteSticker: StickerStyleState? { get }
    func setStickerColor(_ color: RGBA)
    func pickStickerCustom(_ color: RGBA)
    func setStickerEdge(_ on: Bool)
    func setStickerShadow(_ on: Bool)
}

extension EditorModel: StyleBarEditing {}

struct StyleBar<Model: StyleBarEditing>: View {
    @Bindable var model: Model
    let content: StyleBarContent
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.group, style: .circular)
        HStack(spacing: 8) {
            switch content {
            case .colorAndWidth: colorAndWidth
            case .redaction: redaction
            case .spotlight: spotlight
            case .sticker: sticker
            }
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 7)
        .depth(.float, fill: solid ? AnyShapeStyle(Theme.group) : AnyShapeStyle(styleBarFill), radius: Theme.Radius.group)
        .overlay {
            if contrast == .increased {
                Color.clear.inkBorder(shape, width: 1, color: Theme.ink.opacity(0.6))
            }
        }
        .contentShape(shape)
        .contextMenu {
            Button("Reset Style", action: model.resetToolOptions)
                .disabled(!model.canResetToolOptions)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Style"))
    }

    private var solid: Bool { contrast == .increased || reduceTransparency }

    @ViewBuilder private var colorAndWidth: some View {
        if let row = model.paletteColorRow {
            swatches(row)
            StyleBarDivider()
        }
        ForEach(model.paletteControls, id: \.self) { control($0) }
    }

    @ViewBuilder private func control(_ control: StyleBarControl) -> some View {
        switch control {
        case .finish:
            if let finish = model.paletteFinish {
                WordSegmented(selection: finish, options: ShapeFinish.allCases.map { ($0, $0.title) }, choose: model.setFinish)
                    .accessibilityLabel(Text("Outline or filled"))
            }
        case .width:
            stepper
        case .lineDash:
            if let dash = model.paletteLineDash {
                GlyphSegmented(selection: dash, options: LineDash.allCases.map { ($0, $0.title) }, choose: model.setLineDash) { dash, selected in
                    LineDashGlyph(dash: dash, color: StyleBarGlyph.color(selected: selected))
                }
                .accessibilityLabel(Text("Line style"))
            }
        case .penLine:
            if let penLine = model.palettePenLine {
                WordSegmented(selection: penLine, options: PenLine.allCases.map { ($0, $0.title) }, choose: model.setPenLine)
                    .accessibilityLabel(Text("Smooth or as drawn"))
            }
        case .glow:
            if let glow = model.paletteGlow {
                let tint = model.paletteColor
                Toggle("Glow", isOn: Binding(get: { glow }, set: { model.setGlow($0) }))
                    .toggleStyle(GlyphToggleStyle { on in
                        HStack(spacing: 5) {
                            GlowGlyph(on: on, tint: tint.a == 0 ? nil : tint.swiftUIColor)
                            ZStack {
                                Text("Glow").font(Theme.small).hidden()
                                Text("Glow")
                                    .font(on ? Theme.small : .scaled(12))
                                    .foregroundStyle(on ? AnyShapeStyle(Theme.ink) : AnyShapeStyle(ContrastAware(standard: Theme.secondaryText, increased: Theme.ink)))
                            }
                        }
                        .padding(.leading, 4)
                        .padding(.trailing, 8)
                    })
                    .labelsHidden()
                    .frame(height: 24)
                    .themeTip("Glow", detail: "Adds a soft glow in the mark's colour around it.")
            }
        case .calloutOutline:
            if model.paletteOffersCalloutOutline {
                CalloutOutlineMenu(outline: model.paletteCalloutOutline, choose: model.setCalloutOutline)
            }
        case .outline:
            if let shape = model.paletteShape {
                GlyphSegmented(selection: shape, options: BoxShape.allCases.map { ($0, $0.title) }, choose: model.setShape) { shape, selected in
                    StyleBarGlyph(symbol: shape.symbol, selected: selected)
                }
                .accessibilityLabel(Text("Shape"))
            }
        case .alignment:
            if let alignment = model.paletteAlignment {
                GlyphSegmented(selection: alignment, options: TextAlign.allCases.map { ($0, $0.title) }, choose: model.setAlignment) { alignment, selected in
                    StyleBarGlyph(symbol: alignment.symbol, selected: selected)
                }
                .accessibilityLabel(Text("Alignment"))
            }
        case .verticalAlignment:
            if let vertical = model.paletteVerticalAlignment {
                GlyphSegmented(
                    selection: vertical, options: VerticalTextAlign.allCases.map { ($0, $0.title) }, choose: model.setVerticalAlignment
                ) { vertical, selected in
                    StyleBarGlyph(symbol: vertical.symbol, selected: selected)
                }
                .accessibilityLabel(Text("Vertical alignment"))
            }
        }
    }

    @ViewBuilder private var redaction: some View {
        if let redaction = model.paletteRedaction {
            WordSegmented(selection: redaction, options: Redaction.allCases.map { ($0, $0.title) }, choose: model.setRedaction)
                .accessibilityLabel(Text("Blur or pixelate"))
            StyleBarDivider()
            slider(
                "Amount", value: model.paletteRedactionAmount, range: Redaction.amounts.lowerBound...Redaction.amounts.upperBound,
                default: Redaction.defaultAmount
            ) {
                model.setRedactionAmount($0)
            }
            .themeTip("Amount")
        }
    }

    @ViewBuilder private var spotlight: some View {
        if let spotlight = model.paletteSpotlight {
            GlyphSegmented(
                selection: spotlight.shape, options: BoxShape.spotlightShapes.map { ($0, $0.title) }, choose: model.setSpotlightShape
            ) { shape, selected in
                StyleBarGlyph(symbol: shape.symbol, selected: selected)
            }
            .accessibilityLabel(Text("Spotlight shape"))
            StyleBarDivider()
            WordSegmented(
                selection: spotlight.effect, options: SpotlightStyle.Effect.allCases.map { ($0, $0.title) },
                choose: { model.setSpotlightLook(effect: $0, strength: spotlight.strength) }
            )
            .accessibilityLabel(Text("Outside the spotlight"))
            StyleBarDivider()
            slider("Strength", value: spotlight.strength, range: SpotlightStyle.strengths, default: SpotlightStyle.defaultStrength) {
                model.setSpotlightLook(effect: spotlight.effect, strength: $0)
            }
            .themeTip("Strength", detail: "Applies to every spotlight in the image.")
            StyleBarDivider()
            slider("Soft edge", value: spotlight.softEdge, range: 0...1, default: SpotlightStyle.defaultSoftEdge, set: model.setSpotlightSoftEdge)
                .themeTip("Soft edge", detail: "Fades the spotlight into the dim.")
        }
    }

    @ViewBuilder private var sticker: some View {
        if let sticker = model.paletteSticker {
            if sticker.takesTint {
                HStack(spacing: 8) {
                    ForEach(StyleBarSwatches.stickers, id: \.name) { preset in
                        StyleBarSwatch(color: preset.color, name: preset.name, selected: sticker.shownColor == preset.color) {
                            model.setStickerColor(preset.color)
                        }
                    }
                    CustomColorButton(
                        custom: sticker.hasCustomTint ? sticker.shownColor : nil,
                        lastCustom: model.lastCustom,
                        fallback: sticker.shownColor,
                        help: String(localized: "Custom colour"),
                        pick: model.pickStickerCustom,
                        beginPicking: model.beginColorPick,
                        editorShown: { _ in },
                        compact: true
                    )
                }
                .frame(height: 24)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text("Fill"))
                StyleBarDivider()
            }
            if sticker.isSticker {
                StyleBarChip(title: "Edge", detail: "A white edge that follows the sticker's shape.", isOn: sticker.edge, set: model.setStickerEdge)
                StyleBarChip(title: "Shadow", detail: "A soft shadow under the sticker.", isOn: sticker.shadow, set: model.setStickerShadow)
            } else {
                StyleBarChip(title: "Edge", detail: "A white edge and soft shadow that follow the image's shape, so it looks cut out.", isOn: sticker.edge, set: model.setStickerEdge)
            }
        }
    }

    private var labelColor: ContrastAware { ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink) }

    private func swatches(_ row: StyleBarColorRow) -> some View {
        let selected = model.paletteColor
        let presets = StyleBarSwatches.presets(for: row)
        let isClear = selected.a == 0
        let isCustom = !isClear && !presets.contains { $0.color == selected }
        return HStack(spacing: 8) {
            ForEach(presets, id: \.name) { preset in
                StyleBarSwatch(color: row.shown(preset.color), name: preset.name, selected: selected == preset.color) {
                    model.paletteColor = preset.color
                }
            }
            if row.offersTransparent {
                StyleBarSwatch(color: nil, name: String(localized: "Transparent"), selected: isClear) { model.paletteColor = .clear }
            }
            CustomColorButton(
                custom: isCustom ? row.shown(selected) : nil,
                lastCustom: model.lastCustom.map(row.shown),
                fallback: isClear ? RGBA(1, 1, 1) : row.shown(selected),
                help: String(localized: "Custom colour"),
                pick: { model.pickCustom(row.stored($0)) },
                beginPicking: model.beginColorPick,
                editorShown: { _ in },
                compact: true
            )
        }
        .frame(height: 24)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(row.title))
    }

    private var stepper: some View {
        let sizesText = model.sizesText
        return StyleBarSizeBox(
            value: { model.paletteShownSize },
            choices: model.paletteSizeChoices,
            label: sizesText ? String(localized: "Text size") : String(localized: "Line width"),
            step: model.stepLineWidth(by:),
            set: model.setShownSize
        )
    }

    private func slider(
        _ title: LocalizedStringResource, value: Double, range: ClosedRange<Double>, default defaultValue: Double, set: @escaping (Double) -> Void
    ) -> some View {
        HStack(spacing: 6) {
            Text(title).font(Theme.small).foregroundStyle(labelColor).accessibilityHidden(true)
            ThemeSlider(value: Binding(get: { value }, set: set), range: range, width: 72, defaultValue: defaultValue, onEditingChanged: model.setDraggingStyle)
                .frame(height: 24)
                .accessibilityLabel(Text(title))
        }
    }
}

extension LineDash {
    var title: String {
        switch self {
        case .solid: String(localized: "Solid")
        case .dashed: String(localized: "Dashed")
        case .dotted: String(localized: "Dotted")
        }
    }
}

private struct LineDashGlyph: View {
    let dash: LineDash
    let color: ContrastAware

    private static let width: CGFloat = 2
    private static let length: CGFloat = 20

    var body: some View {
        let lengths = dash.pattern(width: Self.width, length: Self.length) ?? []
        Path { path in
            path.move(to: CGPoint(x: Self.width / 2, y: Self.width / 2))
            path.addLine(to: CGPoint(x: Self.width / 2 + Self.length, y: Self.width / 2))
        }
        .stroke(color, style: StrokeStyle(lineWidth: Self.width, lineCap: .round, dash: lengths))
        .frame(width: Self.length + Self.width, height: Self.width)
    }
}

private struct GlowGlyph: View {
    let on: Bool
    let tint: Color?
    @Environment(\.colorSchemeContrast) private var contrast

    private static let length: CGFloat = 12

    var body: some View {
        let line = Path { path in
            path.move(to: CGPoint(x: 5, y: 5))
            path.addLine(to: CGPoint(x: 5 + Self.length, y: 5))
        }
        ZStack {
            line.stroke(halo, style: StrokeStyle(lineWidth: 8, lineCap: .round))
            line.stroke(StyleBarGlyph.color(selected: on), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
        .frame(width: Self.length + 10, height: 10)
    }

    private var halo: Color {
        if on, let tint {
            return tint.opacity(contrast == .increased ? 0.6 : 0.4)
        }
        return Theme.ink.opacity(contrast == .increased ? 0.3 : 0.18)
    }
}

extension StyleBarColorRow {
    var title: String {
        switch self {
        case .line, .highlighter: String(localized: "Line")
        case .counter: String(localized: "Fill")
        case .text: String(localized: "Text")
        case .paper, .bubble: String(localized: "Background")
        }
    }
}

private struct CalloutOutlineMenu: View {
    let outline: RGBA?
    let choose: (RGBA?) -> Void
    @Environment(\.colorSchemeContrast) private var contrast

    private var entries: [ThemeMenuEntry] {
        let none: [ThemeMenuEntry] = [.item("None", selected: outline == nil) { choose(nil) }, .divider]
        return none + StyleBarSwatches.strong.map { preset -> ThemeMenuEntry in
            .item(preset.name, selected: outline == preset.color) { choose(preset.color) }
        }
    }

    var body: some View {
        ThemeDropdown(title: "Outline", entries: entries) {
            HStack(spacing: 5) {
                ring
                Text("Outline")
                    .font(outline == nil ? .scaled(12) : Theme.small)
                    .foregroundStyle(outline == nil ? AnyShapeStyle(ContrastAware(standard: Theme.secondaryText, increased: Theme.ink)) : AnyShapeStyle(Theme.ink))
                Image(systemName: "chevron.up.chevron.down")
                    .font(.scaled(8, weight: .bold))
                    .foregroundStyle(StyleBarGlyph.color(selected: false))
            }
            .padding(.leading, 4)
            .padding(.trailing, 6)
            .frame(height: 24)
            .contentShape(Rectangle())
        }
        .buttonStyle(.halo(radius: 6))
        .themeTip("Outline", detail: "Draws a line round the callout in the colour you pick.")
    }

    private var ring: some View {
        let shape = RoundedRectangle(cornerRadius: 4, style: .circular)
        return ZStack {
            if let outline {
                Color.clear.inkBorder(shape, width: 2, color: outline.swiftUIColor)
                Color.clear.inkBorder(shape, width: 1, color: Theme.ink.opacity(contrast == .increased ? 0.5 : 0.2))
            } else {
                Color.clear.inkBorder(shape, width: 1.5, color: Theme.ink.opacity(contrast == .increased ? 1 : 0.85))
                Path { path in
                    path.move(to: CGPoint(x: 2, y: 12))
                    path.addLine(to: CGPoint(x: 12, y: 2))
                }
                .stroke(StyleBarGlyph.color(selected: false), lineWidth: 1.5)
            }
        }
        .frame(width: 14, height: 14)
    }
}

private struct StyleBarSizeBox: View {
    let value: () -> CGFloat?
    let choices: [CGFloat]
    let label: String
    let step: (Int) -> Void
    let set: (CGFloat) -> Void
    @State private var typed = ""
    @State private var shown = ""
    @State private var clickMonitor: Any?
    @FocusState private var editing: Bool
    @Environment(\.colorSchemeContrast) private var contrast

    private static func format(_ size: CGFloat?) -> String {
        size.map { Double($0).formatted(.number.precision(.fractionLength(0...1)).grouping(.never)) } ?? ""
    }

    var body: some View {
        let track = RoundedRectangle(cornerRadius: 8, style: .circular)
        let value = value()
        HStack(spacing: 0) {
            field
            menu
        }
        .padding(2)
        .background(Theme.fieldFill, in: track)
        .overlay {
            if contrast == .increased {
                Color.clear.inkBorder(track, width: 1, color: Theme.ink.opacity(0.6))
            }
        }
        .onKeyPress(keys: [.upArrow, .downArrow], phases: [.down, .repeat]) { press in
            stepAndShow(press.key == .upArrow ? 1 : -1)
            return .handled
        }
        .onAppear(perform: showValue)
        .onDisappear(perform: stopWatchingClicks)
        .onChange(of: value) { showValue() }
        .onChange(of: editing) {
            if editing {
                watchClicks()
            } else {
                stopWatchingClicks()
                commit()
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(label))
    }

    private var field: some View {
        TextField(text: $typed, prompt: Text(verbatim: "–")) {
            Text(label)
        }
        .textFieldStyle(.plain)
        .font(.scaled(11, weight: .semibold))
        .monospacedDigit()
        .multilineTextAlignment(.center)
        .foregroundStyle(StyleBarGlyph.color(selected: true))
        .frame(width: 30, height: 20)
        .focused($editing)
        .onSubmit {
            commit()
            editing = false
        }
        .onExitCommand {
            showValue()
            editing = false
        }
        .themeTip(label)
        .accessibilityLabel(Text(label))
        .accessibilityValue(value() == nil ? Text("Mixed sizes") : Text(verbatim: Self.format(value())))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: stepAndShow(1)
            case .decrement: stepAndShow(-1)
            @unknown default: break
            }
        }
    }

    private var menu: some View {
        ThemeDropdown(
            title: "Sizes",
            entries: choices.map { size in
                .item(Self.format(size), selected: value().map { abs(size - $0) < 0.01 } ?? false) { set(size) }
            }
        ) {
            Image(systemName: "chevron.up.chevron.down")
                .font(.scaled(8, weight: .bold))
                .foregroundStyle(StyleBarGlyph.color(selected: false))
                .frame(width: 24, height: 20)
                .contentShape(Rectangle().inset(by: -2))
        }
        .buttonStyle(.halo(radius: 6))
        .themeTip("Sizes")
    }

    private func stepAndShow(_ steps: Int) {
        showValue()
        step(steps)
    }

    private func showValue() {
        shown = Self.format(value())
        typed = shown
    }

    private func commit() {
        guard typed != shown else {
            return
        }
        if let size = SizeInput.parse(typed), Self.format(size) != Self.format(value()) {
            set(size)
        }
        showValue()
    }

    private func watchClicks() {
        stopWatchingClicks()
        clickMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { event in
            MainActor.assumeIsolated {
                if !Self.isInFocusedField(event) {
                    commit()
                }
            }
            return event
        }
    }

    private func stopWatchingClicks() {
        if let clickMonitor {
            NSEvent.removeMonitor(clickMonitor)
        }
        clickMonitor = nil
    }

    private static func isInFocusedField(_ event: NSEvent) -> Bool {
        guard let text = event.window?.firstResponder as? NSText else {
            return false
        }
        return text.bounds.contains(text.convert(event.locationInWindow, from: nil))
    }
}

private let styleBarFill = Color(light: .white.opacity(0.97), dark: Color(hex: 0x2C2C30).opacity(0.97))

private struct GlyphSegmented<Value: Hashable, Glyph: View>: View {
    let selection: Value
    let options: [(Value, String)]
    let choose: (Value) -> Void
    @ViewBuilder let glyph: (Value, Bool) -> Glyph

    var body: some View {
        ThemeSegmented(
            selection: Binding(get: { selection }, set: { choose($0) }),
            options: options.map { (value: $0.0, label: $0.1) },
            glyphSize: CGSize(width: 26, height: 20),
            glyph: glyph
        )
    }
}

private struct WordSegmented<Value: Hashable>: View {
    let selection: Value
    let options: [(Value, String)]
    let choose: (Value) -> Void

    var body: some View {
        ThemeSegmented(selection: Binding(get: { selection }, set: { choose($0) }), options: options.map { (value: $0.0, label: $0.1) })
    }
}

private struct StyleBarGlyph: View {
    let symbol: String
    let selected: Bool

    var body: some View {
        Image(systemName: symbol).font(.scaled(11, weight: .semibold)).foregroundStyle(Self.color(selected: selected))
    }

    static func color(selected: Bool) -> ContrastAware {
        selected ? ContrastAware(standard: Theme.ink, increased: Theme.ink) : ContrastAware(standard: Theme.ink.opacity(0.85), increased: Theme.ink)
    }
}

private struct StyleBarChip: View {
    let title: LocalizedStringResource
    let detail: LocalizedStringResource
    let isOn: Bool
    let set: (Bool) -> Void

    var body: some View {
        Toggle(isOn: Binding(get: { isOn }, set: set)) {
            Text(title)
        }
        .toggleStyle(GlyphToggleStyle { on in
            ZStack {
                Text(title).font(Theme.small).hidden()
                Text(title)
                    .font(on ? Theme.small : .scaled(12))
                    .foregroundStyle(on ? AnyShapeStyle(Theme.ink) : AnyShapeStyle(ContrastAware(standard: Theme.secondaryText, increased: Theme.ink)))
            }
            .padding(.horizontal, 8)
        })
        .labelsHidden()
        .frame(height: 24)
        .themeTip(title, detail: detail)
    }
}

private struct StyleBarDivider: View {
    var body: some View {
        Rectangle()
            .fill(Theme.controlEdge)
            .frame(width: 1, height: 18)
            .padding(.vertical, 3)
            .accessibilityHidden(true)
    }
}

private struct StyleBarSwatch: View {
    let color: RGBA?
    let name: String
    let selected: Bool
    let action: () -> Void
    @FocusState private var focused: Bool

    private static let edge = Color(light: .black.opacity(0.12), dark: .white.opacity(0.18))

    var body: some View {
        Button(action: action) {
            Group {
                if let color {
                    Circle().fill(color.swiftUIColor)
                } else {
                    Checkerboard().clipShape(Circle())
                }
            }
            .overlay {
                if !selected {
                    Circle().strokeBorder(Self.edge, lineWidth: 1)
                }
            }
            .frame(width: 20, height: 20)
            .background {
                if selected {
                    Color.clear.inkBorder(Circle(), width: 1.5, color: Theme.ink).padding(-3.5)
                }
            }
            .background {
                if focused {
                    FocusRing(shape: Circle()).padding(selected ? -7.5 : -4)
                }
            }
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .focused($focused)
        .themeTip(name)
        .accessibilityLabel(Text(name))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
