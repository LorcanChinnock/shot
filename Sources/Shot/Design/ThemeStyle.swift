import AppKit
import ShotCore
import SwiftUI

enum Theme {
    static let window = Color(light: Color(hex: 0xF7F6F3), dark: Color(hex: 0x1C1C1F))
    static let sidebar = Color(light: Color(hex: 0xECE9E3), dark: Color(hex: 0x242427))
    static let group = Color(light: .white, dark: Color(hex: 0x2C2C30))
    static let controlFill = Color(light: Color(hex: 0xF1EFEA), dark: Color(hex: 0x3A3A3F))
    static let selectedSegment = Color(light: .white, dark: Color(hex: 0x4A4A50))

    static let ink = Color(light: Color(hex: 0x16161A), dark: Color(hex: 0xEDEBE6))
    static let secondaryText = Color(light: Color(hex: 0x55545A), dark: Color(hex: 0xA9A7AE))
    static let tertiaryText = Color(light: Color(hex: 0x6B6A70), dark: Color(hex: 0xA9A7AE))
    static let accentText = Color(light: Color(hex: 0x8A6A00), dark: Color(hex: 0xF2CC4A))
    static let disabledText = Color(light: Color(hex: 0x16161A).opacity(0.35), dark: Color(hex: 0xEDEBE6).opacity(0.35))

    static let line = Color(light: Color(hex: 0x16161A), dark: Color(hex: 0x050507))
    static let accent = Color(light: Color(hex: 0xFFD43B), dark: Color(hex: 0xF2CC4A))
    static let record = Color(light: Color(hex: 0xE5352B), dark: Color(hex: 0xFF453A))
    static let selection = Color(hex: 0x2B7FFF)
    static let success = Color(hex: 0x34C759)
    static let successFill = Color(light: Color(hex: 0xE3F4E6), dark: Color(hex: 0x34C759).opacity(0.18))
    static let successText = Color(light: Color(hex: 0x1F6B3A), dark: Color(hex: 0x7DDE97))

    static let hairline = Color(light: Color(hex: 0x16161A).opacity(0.08), dark: .white.opacity(0.08))
    static let controlEdge = Color(light: Color(hex: 0x16161A).opacity(0.14), dark: .white.opacity(0.12))
    static let separator = Color(light: Color(hex: 0x16161A).opacity(0.07), dark: .white.opacity(0.08))
    static let fieldFill = Color(light: Color(hex: 0x16161A).opacity(0.06), dark: .white.opacity(0.07))
    static let hover = Color(light: Color(hex: 0x16161A).opacity(0.07), dark: .white.opacity(0.08))
    static let selectedFill = Color(light: Color(hex: 0x16161A).opacity(0.09), dark: .white.opacity(0.12))

    static let secondaryFill = Color(light: .white, dark: Color(hex: 0x3A3A3F))
    static let destructiveText = Color(light: Color(hex: 0xC4271E), dark: Color(hex: 0xFF7B72))
    static let focusRing = Color(light: Color(hex: 0xFFD43B), dark: Color(hex: 0xFFD43B).opacity(0.6))
    static let focusRingIncreased = Color(hex: 0xFFD43B)
    static let focusRingWidth: CGFloat = 4

    static let paper = Color(light: .white, dark: Color(hex: 0x3A3A3F))
    static let glass = group
    static let well = Color(light: Color(hex: 0x16161A).opacity(0.06), dark: Color(hex: 0x1C1C1F))
    static let knob = Color(light: .white, dark: Color(hex: 0x8E8B93))
    static var inkNS: NSColor { NSColor(srgbRed: 0x16 / 255, green: 0x16 / 255, blue: 0x1A / 255, alpha: 1) }
    static var yellowNS: NSColor { NSColor(srgbRed: 1, green: 0xD4 / 255, blue: 0x3B / 255, alpha: 1) }
    static var redNS: NSColor { NSColor(srgbRed: 0xE5 / 255, green: 0x35 / 255, blue: 0x2B / 255, alpha: 1) }
    static var mintNS: NSColor { NSColor(srgbRed: 0x4F / 255, green: 0xE3 / 255, blue: 0xB5 / 255, alpha: 1) }
    static let border: CGFloat = 3
    static let radius: CGFloat = 10
    static let shadow: CGFloat = 4

    struct SidebarTint {
        let tile: Color
        let icon: Color

        init(tile: (light: UInt32, dark: UInt32), icon: (light: UInt32, dark: UInt32)) {
            self.tile = Color(light: Color(hex: tile.light), dark: Color(hex: tile.dark))
            self.icon = Color(light: Color(hex: icon.light), dark: Color(hex: icon.dark))
        }

        static let recording = SidebarTint(tile: (0xFFE1DE, 0x4A2220), icon: (0xC4271E, 0xFF7B72))
    }

    static let screenshotsIcon = Color(light: Color(hex: 0x5B4BD6), dark: Color(hex: 0xA99BFF))
    static let recordingsIcon = Color(light: Color(hex: 0xC4271E), dark: Color(hex: 0xFF7B72))
    static let gifsIcon = Color(light: Color(hex: 0x1D6FB8), dark: Color(hex: 0x7DBBFF))

    enum Radius {
        static let control: CGFloat = 6
        static let group: CGFloat = 10
        static let panel: CGFloat = 14
        static let tiny: CGFloat = 4
        static let chip = control
        static let inset = control
        static let button = control
        static func full(height: CGFloat) -> CGFloat { height / 2 }
    }

    enum Depth {
        case rest, group, float
    }

    static let minGap: CGFloat = 6
    static let windowInset: CGFloat = 24
    static let groupInset: CGFloat = 7
    static let sectionGap: CGFloat = 16

    static let yellow = accent
    static let red = record
    static let pink = Color(light: Color(hex: 0xFF7AB6), dark: Color(hex: 0xE58BB3))
    static let mint = Color(light: Color(hex: 0x4FE3B5), dark: Color(hex: 0x62CDAB))
    static let sky = Color(light: Color(hex: 0x6FC3FF), dark: Color(hex: 0x80BBE6))
    static let violet = Color(light: Color(hex: 0x9B8CFF), dark: Color(hex: 0x9C92E3))
    static let orange = Color(light: Color(hex: 0xFF9F43), dark: Color(hex: 0xE8A060))
    static let lime = Color(light: Color(hex: 0xB6E24B), dark: Color(hex: 0xB1CF62))

    static let display = ScaledFont.scaled(28, weight: .heavy)
    static let windowTitle = ScaledFont.scaled(20, weight: .bold)
    static let section = ScaledFont.scaled(15, weight: .bold)
    static let small = ScaledFont.scaled(12, weight: .semibold)
    static let body = ScaledFont.scaled(13)
    static let numbers = ScaledFont.scaled(13, weight: .bold, design: .monospaced, tabular: true)
    static let keycap = ScaledFont.scaled(11, design: .monospaced)

    static func title(_ size: CGFloat) -> ScaledFont { .scaled(size, weight: .bold) }
    static let label = ScaledFont.scaled(13, weight: .semibold)
    static let caption = ScaledFont.scaled(11)
    static let mono = numbers
    static let toolIcon = ScaledFont.scaled(13, weight: .semibold)
    static let sectionCaption = ScaledFont.scaled(11, weight: .semibold)

    static func underInk(_ width: CGFloat, scale: CGFloat = 1) -> CGFloat { (width / 2 * scale).rounded(.up) / scale }

    static func inkWidth(_ width: CGFloat, scale: CGFloat = 1) -> CGFloat { max(1, (width * scale).rounded()) / scale }

    static func inkOffset(_ offset: CGFloat, scale: CGFloat = 1) -> CGFloat { (offset * scale).rounded() / scale }

    static func faded(_ opacity: Double) -> ContrastAware {
        ContrastAware(standard: ink.opacity(opacity), increased: ink)
    }

    static func faint(_ opacity: Double) -> ContrastAware {
        ContrastAware(standard: ink.opacity(opacity), increased: ink.opacity(max(opacity, 0.6)))
    }
}

extension EnvironmentValues {
    @Entry var textSize = TextSize.standard
    @Entry var tightToolbar = false
    @Entry var toolSelection: Namespace.ID?
}

extension View {
    func slidingToolSelection(_ namespace: Namespace.ID, selected: some Equatable, reduceMotion: Bool) -> some View {
        environment(\.toolSelection, namespace)
            .animation(Motion.animation(.selectionSlide, reduceMotion: reduceMotion), value: selected)
    }
}

struct ScaledFont {
    let size: CGFloat
    var weight: Font.Weight?
    var design: Font.Design?
    var tabular = false

    static func scaled(_ size: CGFloat, weight: Font.Weight? = nil, design: Font.Design? = nil, tabular: Bool = false) -> ScaledFont {
        ScaledFont(size: size, weight: weight, design: design, tabular: tabular)
    }

    func resolved(_ textSize: TextSize) -> Font {
        let font = Font.system(size: textSize.points(size), weight: weight, design: design)
        return tabular ? font.monospacedDigit() : font
    }

    func points(_ textSize: TextSize) -> CGFloat { textSize.points(size) }
}

private struct ScaledFontModifier: ViewModifier {
    let font: ScaledFont
    @Environment(\.textSize) private var textSize

    func body(content: Content) -> some View {
        content.font(font.resolved(textSize))
    }
}

extension View {
    func font(_ font: ScaledFont) -> some View {
        modifier(ScaledFontModifier(font: font))
    }
}

extension View {
    func solidOverCapture() -> some View {
        presentationBackground(Theme.window)
    }
}

struct ContrastAware: ShapeStyle {
    let standard: Color
    let increased: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        environment.colorSchemeContrast == .increased ? increased : standard
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    init(light: Color, dark: Color) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            NSColor(appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light)
        })
    }
}

private struct InkOnFill: ViewModifier {
    private static let darkInkAboveLuminance: Float = 0.18
    private static let leastOpacityThatSetsInk: Float = 0.5

    let fill: Color?
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content.environment(\.colorScheme, scheme)
    }

    private var scheme: ColorScheme {
        guard colorScheme == .dark, let fill else { return colorScheme }
        var environment = EnvironmentValues()
        environment.colorScheme = .dark
        let color = fill.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return color.opacity >= Self.leastOpacityThatSetsInk && luminance > Self.darkInkAboveLuminance ? .light : .dark
    }
}

extension View {
    func inkOnFill(_ fill: Color?) -> some View {
        modifier(InkOnFill(fill: fill))
    }
}

private struct InkOutline<S: InsettableShape>: Shape {
    let shape: S
    let border: CGFloat
    let shadow: CGFloat

    func path(in rect: CGRect) -> Path {
        let body = shape.path(in: rect)
        let steps = Int(shadow * 2)
        let swept = steps == 0 ? body : (1...steps).reduce(body) { outline, step in
            let distance = shadow * CGFloat(step) / CGFloat(steps)
            return outline.union(body.offsetBy(dx: distance, dy: distance))
        }
        return swept.subtracting(shape.inset(by: border).path(in: rect))
    }
}

struct ThemeSurface<S: InsettableShape, Fill: ShapeStyle>: ViewModifier {
    let shape: S
    let fill: Fill
    var glass = false
    var shadow = Theme.shadow
    var border = Theme.border
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.displayScale) private var scale

    func body(content: Content) -> some View {
        let border = Theme.inkWidth(border, scale: scale)
        let shadow = Theme.inkOffset(shadow, scale: scale)
        return content
            .inkOnFill(fill as? Color)
            .background {
                ZStack {
                    if glass, contrast == .increased || reduceTransparency {
                        shape.inset(by: Theme.underInk(border, scale: scale)).fill(Theme.group)
                    } else if glass {
                        shape.inset(by: Theme.underInk(border, scale: scale)).fill(.ultraThinMaterial)
                    }
                    shape.inset(by: Theme.underInk(border, scale: scale)).fill(fill)
                }
            }
            .overlay(InkOutline(shape: shape, border: border, shadow: shadow).fill(Theme.line))
    }
}

private struct DepthSurface<Fill: ShapeStyle>: ViewModifier {
    let level: Theme.Depth
    let fill: Fill
    let radius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .circular)
        let dark = colorScheme == .dark
        let ink = Color(hex: 0x16161A)
        content
            .background(fill, in: shape)
            .overlay(shape.strokeBorder(edge, lineWidth: edgeWidth(dark)))
            .shadow(color: shadow(dark, ink: ink).color, radius: shadow(dark, ink: ink).blur / 2, y: shadow(dark, ink: ink).y)
    }

    private var edge: Color {
        switch level {
        case .rest: Theme.controlEdge
        case .group: Theme.hairline
        case .float: Color(light: .black.opacity(0.2), dark: .white.opacity(0.14))
        }
    }

    private func edgeWidth(_ dark: Bool) -> CGFloat {
        switch level {
        case .rest: dark ? 0.5 : 1
        case .group: 1
        case .float: 0.5
        }
    }

    private func shadow(_ dark: Bool, ink: Color) -> (color: Color, blur: CGFloat, y: CGFloat) {
        switch level {
        case .rest: (dark ? .black.opacity(0.3) : ink.opacity(0.06), 1, 1)
        case .group: (dark ? .black.opacity(0.3) : ink.opacity(0.04), 2, 1)
        case .float: (dark ? .black.opacity(0.45) : ink.opacity(0.16), 24, 8)
        }
    }
}

extension View {
    func themeSurface<Fill: ShapeStyle>(_ fill: Fill, glass: Bool = false, radius: CGFloat = Theme.radius, shadow: CGFloat = Theme.shadow, border: CGFloat = Theme.border) -> some View {
        modifier(ThemeSurface(shape: RoundedRectangle(cornerRadius: radius, style: .circular), fill: fill, glass: glass, shadow: shadow, border: border))
    }

    func themeCircle<Fill: ShapeStyle>(_ fill: Fill, shadow: CGFloat = Theme.shadow) -> some View {
        modifier(ThemeSurface(shape: Circle(), fill: fill, shadow: shadow))
    }

    func glassCard() -> some View {
        themeSurface(Theme.glass, glass: true)
    }

    func depth<Fill: ShapeStyle>(_ level: Theme.Depth, fill: Fill, radius: CGFloat = Theme.Radius.group) -> some View {
        modifier(DepthSurface(level: level, fill: fill, radius: radius))
    }

    func sectionCaption() -> some View {
        font(Theme.sectionCaption).tracking(1.2).foregroundStyle(Theme.faded(0.75))
    }

    func inkBorder<S: InsettableShape>(_ shape: S, width: CGFloat, color: Color = Theme.line, dash: [CGFloat] = []) -> some View {
        modifier(InkBorder(shape: shape, width: width, color: color, dash: dash))
    }
}

private struct InkBorder<S: InsettableShape>: ViewModifier {
    let shape: S
    let width: CGFloat
    let color: Color
    let dash: [CGFloat]
    @Environment(\.displayScale) private var scale

    func body(content: Content) -> some View {
        let width = Theme.inkWidth(width, scale: scale)
        content
            .clipShape(shape.inset(by: Theme.underInk(width, scale: scale)))
            .overlay(shape.strokeBorder(color, style: StrokeStyle(lineWidth: width, dash: dash)).allowsHitTesting(false))
    }
}

struct GlassBackdrop: View {
    var body: some View {
        Theme.window
    }
}

struct ThemeButtonStyle: PrimitiveButtonStyle {
    enum Kind {
        case main
        case secondary
        case popUp
        case plain
        case toolbar
        case tool
    }

    var kind: Kind
    var isOn: Bool
    var destructive: Bool
    var floating: Bool
    var large: Bool

    init(_ kind: Kind = .secondary, isOn: Bool = false, destructive: Bool = false, floating: Bool = false, large: Bool = false) {
        self.kind = kind
        self.isOn = isOn
        self.destructive = destructive
        self.floating = floating
        self.large = large
    }

    func makeBody(configuration: Configuration) -> some View {
        ThemeButtonFocus(style: self, configuration: configuration)
    }
}

private struct ThemeButtonFocus: View {
    let style: ThemeButtonStyle
    let configuration: PrimitiveButtonStyleConfiguration
    @FocusState private var focused: Bool

    var body: some View {
        Button(configuration)
            .buttonStyle(ThemeButtonLook(style: style, focused: focused))
            .focusEffectDisabled()
            .focused($focused)
    }
}

struct HaloButtonStyle: PrimitiveButtonStyle {
    var radius: CGFloat = Theme.Radius.control

    func makeBody(configuration: Configuration) -> some View {
        HaloButtonFocus(radius: radius, configuration: configuration)
    }
}

extension PrimitiveButtonStyle where Self == HaloButtonStyle {
    static var halo: HaloButtonStyle { HaloButtonStyle() }
    static func halo(radius: CGFloat) -> HaloButtonStyle { HaloButtonStyle(radius: radius) }
}

private struct HaloButtonFocus: View {
    let radius: CGFloat
    let configuration: PrimitiveButtonStyleConfiguration
    @FocusState private var focused: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(configuration)
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .focused($focused)
            .focusHalo(focused && isEnabled, radius: radius)
    }
}

struct FocusRing<S: InsettableShape>: View {
    let shape: S
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    private var increased: Bool { contrast == .increased }

    var body: some View {
        let ring = Color.clear.inkBorder(shape, width: Theme.focusRingWidth, color: increased ? Theme.focusRingIncreased : Theme.focusRing)
        if colorScheme == .light {
            ring.inkBorder(shape, width: increased ? 2.5 : 1.5, color: Theme.ink)
        } else {
            ring
        }
    }
}

extension View {
    func focusHalo(_ shown: Bool, radius: CGFloat = Theme.Radius.control) -> some View {
        background {
            if shown {
                FocusRing(shape: RoundedRectangle(cornerRadius: radius + 4, style: .circular))
                    .padding(-4)
            }
        }
    }
}

private struct ThemeButtonLook: ButtonStyle {
    let style: ThemeButtonStyle
    let focused: Bool

    func makeBody(configuration: Configuration) -> some View {
        ThemeButtonBody(style: style, label: configuration.label, pressed: configuration.isPressed, isFocused: focused)
    }
}

private struct ThemeButtonBody: View {
    let style: ThemeButtonStyle
    let label: ButtonStyleConfiguration.Label
    let pressed: Bool
    let isFocused: Bool
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var scale
    @Environment(\.tightToolbar) private var tightToolbar
    @Environment(\.toolSelection) private var toolSelection
    @State private var hovering = false

    private static let onAccent = Color(hex: 0x16161A)

    private var floating: Bool { style.floating }
    private var increased: Bool { contrast == .increased }

    private var inked: Bool {
        guard isEnabled else { return false }
        return style.kind == .main || (style.kind == .tool && style.isOn)
    }

    private var bordered: Bool { style.kind == .secondary || style.kind == .popUp || (style.kind == .main && !isEnabled) }
    private var borderless: Bool { style.kind == .toolbar || (style.kind == .tool && !inked) }
    private var toolbarSized: Bool { style.kind == .toolbar || style.kind == .tool }

    private var radius: CGFloat { floating ? Theme.Radius.group : Theme.Radius.control }
    private var inkColor: Color { floating ? .black : Theme.line }
    private var drop: CGFloat { Theme.inkOffset(style.kind == .tool ? 1.5 : 2, scale: scale) }
    private var sinks: Bool { inked && pressed && !reduceMotion }
    private var slidingInk: Bool { inked && style.kind == .tool && toolSelection != nil }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .circular)
        label
            .font(font)
            .foregroundStyle(foreground)
            .lineLimit(1)
            .opacity(style.kind == .plain && pressed ? 0.6 : 1)
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .frame(minWidth: toolbarSized ? (floating ? 36 : 30) : nil, minHeight: toolbarSized ? (floating ? 32 : 28) : nil)
            .background(fill, in: shape)
            .overlay {
                if pressed, style.kind != .plain, !sinks {
                    shape.fill(inked ? Theme.line.opacity(0.12) : (floating ? Color.white.opacity(0.08) : Theme.hover))
                }
            }
            .modifier(ButtonEdge(shape: shape, width: edgeWidth, color: edgeColor))
            .background {
                if slidingInk, let toolSelection {
                    plate(shape).matchedGeometryEffect(id: "selectedTool", in: toolSelection)
                } else if inked {
                    shape.fill(inkColor).offset(y: sinks ? 0 : drop)
                }
            }
            .shadow(color: restShadow, radius: 0.5, y: 1)
            .offset(y: sinks ? drop : 0)
            .background {
                if isEnabled, isFocused || (bordered && style.isOn) {
                    FocusRing(shape: RoundedRectangle(cornerRadius: radius + 4, style: .circular))
                        .padding(-4)
                }
            }
            .environment(\.colorScheme, floating ? .dark : colorScheme)
            .contentShape(shape)
            .onHover { hovering = $0 }
            .accessibilityAddTraits(style.isOn ? .isSelected : [])
            .animation(Motion.animation(.press, reduceMotion: reduceMotion), value: pressed)
    }

    private func plate(_ shape: RoundedRectangle) -> some View {
        ZStack {
            shape.fill(inkColor).offset(y: sinks ? 0 : drop)
            shape.fill(Theme.accent).inkBorder(shape, width: 1.5, color: inkColor)
        }
    }

    private var font: ScaledFont {
        switch style.kind {
        case .main: Theme.label
        case .secondary, .popUp: Theme.body
        case .plain: .scaled(13, weight: .medium)
        case .toolbar, .tool: .scaled(12, weight: .medium)
        }
    }

    private var horizontalPadding: CGFloat {
        switch style.kind {
        case .main, .secondary: style.large ? 20 : 14
        case .popUp: 9
        case .plain: 6
        case .toolbar, .tool: tightToolbar ? 4 : 7
        }
    }

    private var verticalPadding: CGFloat {
        switch style.kind {
        case .main, .secondary: floating ? 8 : (style.large ? 7 : 5)
        case .popUp: 3
        case .plain, .toolbar, .tool: 5
        }
    }

    private var fill: AnyShapeStyle {
        if slidingInk {
            return AnyShapeStyle(Color.clear)
        }
        if inked {
            guard style.kind == .main, style.destructive else { return AnyShapeStyle(Theme.accent) }
            return AnyShapeStyle(increased ? Color(hex: 0xC4271E) : Theme.record)
        }
        if bordered {
            return AnyShapeStyle(floating ? Color.white.opacity(0.12) : Theme.secondaryFill)
        }
        if borderless, isEnabled, style.isOn {
            return AnyShapeStyle(floating ? Color.white.opacity(0.16) : Theme.hover)
        }
        if borderless, isEnabled, hovering {
            return AnyShapeStyle(Theme.hover)
        }
        return AnyShapeStyle(Color.clear)
    }

    private var foreground: AnyShapeStyle {
        if !isEnabled {
            return AnyShapeStyle(floating ? Color.white.opacity(0.35) : Theme.disabledText)
        }
        if inked {
            return AnyShapeStyle(style.kind == .main && style.destructive ? Color.white : Self.onAccent)
        }
        if style.destructive {
            return AnyShapeStyle(Theme.destructiveText)
        }
        switch style.kind {
        case .main, .secondary, .popUp:
            return AnyShapeStyle(floating ? Color.white : Theme.ink)
        case .plain:
            return floating ? AnyShapeStyle(Color.white.opacity(increased ? 1 : 0.8)) : AnyShapeStyle(Theme.accentText)
        case .toolbar, .tool:
            if floating {
                return AnyShapeStyle(Color.white.opacity(style.isOn || increased ? 1 : 0.82))
            }
            return style.isOn ? AnyShapeStyle(Theme.ink) : AnyShapeStyle(Theme.faded(0.85))
        }
    }

    private var edgeWidth: CGFloat {
        if slidingInk { return 0 }
        if inked { return 1.5 }
        guard bordered, !floating else { return 0 }
        return colorScheme == .dark && !increased ? 0.5 : 1
    }

    private var edgeColor: Color {
        if inked { return inkColor }
        if style.destructive, isEnabled { return Color(hex: 0xC4271E).opacity(increased ? 1 : 0.4) }
        if increased { return Theme.ink.opacity(0.6) }
        return isEnabled ? Theme.controlEdge : Theme.hairline
    }

    private var restShadow: Color {
        guard bordered, isEnabled, !floating else { return .clear }
        return colorScheme == .dark ? .black.opacity(0.3) : Color(hex: 0x16161A).opacity(0.06)
    }
}

private struct ButtonEdge<S: InsettableShape>: ViewModifier {
    let shape: S
    let width: CGFloat
    let color: Color

    func body(content: Content) -> some View {
        if width > 0 {
            content.inkBorder(shape, width: width, color: color)
        } else {
            content
        }
    }
}

extension Theme {
    static let quietTrack = Color(light: Color(hex: 0x16161A).opacity(0.12), dark: .white.opacity(0.16))
}

struct ThemeToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        ThemeSwitch(configuration: configuration)
    }
}

private struct ThemeSwitch: View {
    let configuration: ToggleStyleConfiguration
    @FocusState private var focused: Bool
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            withAnimation(reduceMotion ? nil : .spring(response: 0.2, dampingFraction: 0.82)) {
                configuration.isOn.toggle()
            }
        } label: {
            SwitchPicture(isOn: configuration.isOn)
                .background {
                    if focused, isEnabled {
                        FocusRing(shape: Capsule()).padding(-4)
                    }
                }
                .opacity(isEnabled ? 1 : 0.45)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .focused($focused)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
                .toggleStyle(.switch)
        }
    }
}

struct SwitchPicture: View {
    let isOn: Bool
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let edge: CGFloat = contrast == .increased ? 1 : 0
        ZStack(alignment: isOn ? .trailing : .leading) {
            Capsule().fill(isOn ? Theme.accent : Theme.quietTrack)
            Circle().fill(.white)
                .modifier(ButtonEdge(shape: Circle(), width: edge, color: Color(hex: 0x16161A).opacity(0.6)))
                .frame(width: 20, height: 20)
                .shadow(color: .black.opacity(0.3), radius: 1, y: 0.5)
                .padding(1)
        }
        .frame(width: 38, height: 22)
        .modifier(ButtonEdge(shape: Capsule(), width: edge, color: Theme.ink.opacity(0.6)))
    }
}

struct ThemeCheckboxStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        ThemeCheckbox(configuration: configuration)
    }
}

private struct ThemeCheckbox: View {
    let configuration: ToggleStyleConfiguration
    @FocusState private var focused: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: 7) {
                CheckboxMark(checked: configuration.isOn, focused: focused)
                configuration.label
                    .font(Theme.body)
                    .foregroundStyle(isEnabled ? AnyShapeStyle(Theme.ink) : AnyShapeStyle(Theme.disabledText))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .focused($focused)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
                .toggleStyle(.checkbox)
        }
    }
}

struct CheckboxMark: View {
    let checked: Bool
    var size: CGFloat = 16
    var focused = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size / 4, style: .circular)
        shape.fill(checked ? Theme.accent : Theme.secondaryFill)
            .overlay {
                if checked {
                    Image(systemName: "checkmark")
                        .font(.system(size: size * 0.56, weight: .heavy))
                        .foregroundStyle(Color(hex: 0x16161A))
                }
            }
            .inkBorder(shape, width: checked ? 1.5 : 1, color: edge)
            .shadow(color: checked ? .clear : (colorScheme == .dark ? .black.opacity(0.3) : Color(hex: 0x16161A).opacity(0.06)), radius: 0.5, y: 1)
            .frame(width: size, height: size)
            .background {
                if focused, isEnabled {
                    FocusRing(shape: RoundedRectangle(cornerRadius: size / 4 + 4, style: .circular)).padding(-4)
                }
            }
            .opacity(isEnabled ? 1 : 0.45)
    }

    private var edge: Color {
        if checked { return Theme.line }
        return contrast == .increased ? Theme.ink.opacity(0.6) : Theme.controlEdge
    }
}

struct ThemeSegmented<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [(value: Value, label: String)]
    private var glyph: ((Value, Bool) -> AnyView)?
    private var glyphSize = CGSize(width: 26, height: 20)
    private var fills = false
    @Namespace private var thumb
    @FocusState private var focused: Bool
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.settingRowTitle) private var rowTitle

    init(selection: Binding<Value>, options: [(value: Value, label: LocalizedStringResource)]) {
        self.init(selection: selection, options: options.map { ($0.value, String(localized: $0.label)) })
    }

    @_disfavoredOverload
    init<S: StringProtocol>(selection: Binding<Value>, options: [(value: Value, label: S)]) {
        _selection = selection
        self.options = options.map { ($0.value, String($0.label)) }
    }

    init<Glyph: View>(selection: Binding<Value>, options: [(value: Value, label: String)], glyphSize: CGSize, @ViewBuilder glyph: @escaping (Value, Bool) -> Glyph) {
        _selection = selection
        self.options = options
        self.glyph = { AnyView(glyph($0, $1)) }
        self.glyphSize = glyphSize
    }

    private static var trackRadius: CGFloat { 8 }

    func fillingWidth() -> Self {
        var copy = self
        copy.fills = true
        return copy
    }

    var body: some View {
        let track = RoundedRectangle(cornerRadius: Self.trackRadius, style: .circular)
        HStack(spacing: 0) {
            ForEach(options.indices, id: \.self) { index in
                segment(options[index])
            }
        }
        .padding(2)
        .background(Theme.fieldFill, in: track)
        .modifier(ButtonEdge(shape: track, width: contrast == .increased ? 1 : 0, color: Theme.ink.opacity(0.6)))
        .opacity(isEnabled ? 1 : 0.5)
        .fixedSize(horizontal: !fills, vertical: true)
        .background {
            if focused, isEnabled {
                FocusRing(shape: RoundedRectangle(cornerRadius: Self.trackRadius + 4, style: .circular)).padding(-4)
            }
        }
        .focusable(interactions: .activate)
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(keys: [.leftArrow, .rightArrow], phases: [.down, .repeat]) { press in
            step(by: press.key == .rightArrow ? 1 : -1)
            return .handled
        }
        .accessibilityRepresentation {
            Picker(selection: $selection) {
                ForEach(options.indices, id: \.self) { index in
                    Text(options[index].label).tag(options[index].value)
                }
            } label: {
                Text(verbatim: rowTitle ?? "")
            }
            .pickerStyle(.segmented)
        }
    }

    @ViewBuilder private func segment(_ option: (value: Value, label: String)) -> some View {
        if let glyph {
            let selected = option.value == selection
            glyph(option.value, selected)
                .frame(width: glyphSize.width, height: glyphSize.height)
                .background {
                    if selected {
                        SegmentThumb().matchedGeometryEffect(id: "thumb", in: thumb)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { select(option.value) }
                .themeTip(option.label)
        } else {
            textSegment(option)
        }
    }

    private func textSegment(_ option: (value: Value, label: String)) -> some View {
        let selected = option.value == selection
        return ZStack {
            Text(option.label).font(Theme.small).hidden()
            Text(option.label)
                .font(selected ? Theme.small : .scaled(12))
                .foregroundStyle(selected ? AnyShapeStyle(Theme.ink) : AnyShapeStyle(ContrastAware(standard: Theme.secondaryText, increased: Theme.ink)))
        }
        .lineLimit(1)
        .padding(.horizontal, fills ? 4 : 12)
        .padding(.vertical, 3)
        .frame(maxWidth: fills ? .infinity : nil)
        .background {
            if selected {
                SegmentThumb().matchedGeometryEffect(id: "thumb", in: thumb)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { select(option.value) }
    }

    private func select(_ value: Value) {
        guard isEnabled, value != selection else {
            return
        }
        withAnimation(Motion.animation(.selectionSlide, reduceMotion: reduceMotion)) {
            selection = value
        }
    }

    private func step(by offset: Int) {
        guard let index = options.firstIndex(where: { $0.value == selection }) else {
            return
        }
        let next = min(max(index + offset, 0), options.count - 1)
        select(options[next].value)
    }
}

private struct SegmentThumb: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.control, style: .circular)
        let dark = colorScheme == .dark
        shape.fill(Theme.selectedSegment)
            .modifier(ButtonEdge(shape: shape, width: contrast == .increased ? 1 : (dark ? 0 : 0.5), color: contrast == .increased ? Theme.ink.opacity(0.6) : Color(hex: 0x16161A).opacity(0.12)))
            .shadow(color: dark ? .black.opacity(0.3) : Color(hex: 0x16161A).opacity(0.14), radius: 1, y: 1)
    }
}

struct GlyphToggleStyle<Glyph: View>: ToggleStyle {
    var glyphSize = CGSize(width: 26, height: 20)
    @ViewBuilder let glyph: (Bool) -> Glyph

    func makeBody(configuration: Configuration) -> some View {
        GlyphToggle(configuration: configuration, glyphSize: glyphSize, glyph: glyph(configuration.isOn))
    }
}

private struct GlyphToggle<Glyph: View>: View {
    let configuration: ToggleStyleConfiguration
    let glyphSize: CGSize
    let glyph: Glyph
    @FocusState private var focused: Bool
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let track = RoundedRectangle(cornerRadius: 8, style: .circular)
        Button {
            withAnimation(Motion.animation(.selectionSlide, reduceMotion: reduceMotion)) {
                configuration.isOn.toggle()
            }
        } label: {
            glyph
                .frame(minWidth: glyphSize.width, minHeight: glyphSize.height)
                .background {
                    if configuration.isOn {
                        SegmentThumb().transition(.opacity)
                    }
                }
                .padding(2)
                .background(Theme.fieldFill, in: track)
                .modifier(ButtonEdge(shape: track, width: contrast == .increased ? 1 : 0, color: Theme.ink.opacity(0.6)))
                .background {
                    if focused, isEnabled {
                        FocusRing(shape: RoundedRectangle(cornerRadius: 12, style: .circular)).padding(-4)
                    }
                }
                .opacity(isEnabled ? 1 : 0.5)
                .contentShape(track)
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .focused($focused)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}

extension EnvironmentValues {
    @Entry var settingsQuery = ""
    @Entry var settingsContext: [String] = []
}

struct SettingsGroupHeading: View {
    let title: String

    init(_ title: LocalizedStringResource) {
        self.title = String(localized: title)
    }

    @_disfavoredOverload
    init<S: StringProtocol>(_ title: S) {
        self.title = String(title)
    }

    var body: some View {
        Text(title)
            .font(.scaled(12, weight: .semibold))
            .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
            .padding(.leading, 12)
            .accessibilityAddTraits(.isHeader)
    }
}

struct SettingsCard<Content: View>: View {
    var title: LocalizedStringResource?
    var note: LocalizedStringResource?
    @ViewBuilder let content: Content
    @Environment(\.settingsContext) private var context
    @Environment(\.settingsQuery) private var query

    var body: some View {
        let heading = title.map { String(localized: $0) }
        Group(subviews: content) { rows in
            if let first = rows.first {
                VStack(alignment: .leading, spacing: 6) {
                    if let heading {
                        SettingsGroupHeading(heading)
                    }
                    VStack(spacing: 0) {
                        ForEach(rows) { row in
                            if row.id != first.id {
                                Theme.separator.frame(height: 1)
                            }
                            row
                        }
                    }
                    .depth(.group, fill: Theme.group, radius: Theme.Radius.group)
                    if let note, !SettingsSearch.isSearching(query) {
                        Text(note)
                            .font(Theme.caption)
                            .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
                            .lineSpacing(1.5)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 12)
                            .padding(.top, 2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .environment(\.settingsContext, context + (heading.map { [$0] } ?? []))
    }
}

struct SettingRow<Control: View>: View {
    struct Icon {
        let symbol: String
        var tint: Color = Theme.ink.opacity(0.85)
    }

    let title: String
    var subtitle: String?
    var icon: Icon?
    var words: String?
    @ViewBuilder let control: Control
    @Environment(\.settingsQuery) private var query
    @Environment(\.settingsContext) private var context

    init(title: LocalizedStringResource, subtitle: LocalizedStringResource? = nil, words: String? = nil, @ViewBuilder control: () -> Control) {
        self.init(title: String(localized: title), subtitle: subtitle.map { String(localized: $0) }, words: words, control: control)
    }

    @_disfavoredOverload
    init<S: StringProtocol>(title: S, subtitle: String? = nil, icon: Icon? = nil, words: String? = nil, @ViewBuilder control: () -> Control) {
        self.title = String(title)
        self.subtitle = subtitle
        self.icon = icon
        self.words = words
        self.control = control()
    }

    var body: some View {
        if SettingsSearch.matches(query, in: context + [title, subtitle ?? "", words ?? ""]) {
            SettingRowLayout {
                HStack(alignment: .center, spacing: 12) {
                    if let icon {
                        Image(systemName: icon.symbol)
                            .font(.scaled(14, weight: .medium))
                            .foregroundStyle(icon.tint)
                            .frame(width: 16)
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(Theme.body).foregroundStyle(Theme.ink)
                        if let subtitle {
                            Text(subtitle)
                                .font(Theme.caption)
                                .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                HStack(spacing: 16) {
                    control
                }
                .environment(\.settingRowTitle, title)
            }
            .padding(.vertical, 9)
            .padding(.horizontal, 14)
        }
    }
}

private struct SettingRowLayout: Layout {
    private let spacing: CGFloat = 16
    private let stackedSpacing: CGFloat = 8

    private struct Measure {
        let stacks: Bool
        let title: CGSize
        let control: CGSize
    }

    private func measure(_ width: CGFloat, _ subviews: Subviews) -> Measure? {
        guard subviews.count == 2 else {
            return nil
        }
        let title = subviews[0], control = subviews[1]
        let narrowest = control.sizeThatFits(ProposedViewSize(width: 0, height: nil)).width
        let titleIdeal = title.sizeThatFits(.unspecified).width
        if SettingRowFit.stacks(width: width, controlWidth: narrowest, titleWidth: titleIdeal, spacing: spacing) {
            return Measure(
                stacks: true,
                title: title.sizeThatFits(ProposedViewSize(width: width, height: nil)),
                control: control.sizeThatFits(ProposedViewSize(width: width, height: nil))
            )
        }
        let titleSize = title.sizeThatFits(ProposedViewSize(width: min(titleIdeal, width - narrowest - spacing), height: nil))
        let controlSize = control.sizeThatFits(ProposedViewSize(width: width - titleSize.width - spacing, height: nil))
        return Measure(stacks: false, title: titleSize, control: controlSize)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? subviews.reduce(spacing) { $0 + $1.sizeThatFits(.unspecified).width }
        guard let m = measure(width, subviews) else {
            return .zero
        }
        return CGSize(
            width: width,
            height: m.stacks ? m.title.height + stackedSpacing + m.control.height : max(m.title.height, m.control.height)
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let m = measure(bounds.width, subviews) else {
            return
        }
        if m.stacks {
            subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(m.title))
            subviews[1].place(
                at: CGPoint(x: bounds.minX, y: bounds.minY + m.title.height + stackedSpacing),
                proposal: ProposedViewSize(m.control)
            )
        } else {
            subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading, proposal: ProposedViewSize(m.title))
            subviews[1].place(at: CGPoint(x: bounds.maxX, y: bounds.midY), anchor: .trailing, proposal: ProposedViewSize(m.control))
        }
    }
}

struct ToggleRow: View {
    let title: LocalizedStringResource
    var subtitle: LocalizedStringResource?
    @Binding var isOn: Bool

    var body: some View {
        SettingRow(title: title, subtitle: subtitle) {
            Toggle(String(localized: title), isOn: $isOn).toggleStyle(ThemeToggleStyle()).labelsHidden()
                .accessibilityLabel(Text(title))
                .accessibilityHint(subtitle.map { Text($0) } ?? Text(verbatim: ""))
        }
    }
}

extension EnvironmentValues {
    @Entry var settingRowTitle: String?
}

extension View {
    func hiddenWhileSearching() -> some View {
        modifier(HiddenWhileSearching())
    }
}

private struct HiddenWhileSearching: ViewModifier {
    @Environment(\.settingsQuery) private var query

    func body(content: Content) -> some View {
        if !SettingsSearch.isSearching(query) {
            content
        }
    }
}
