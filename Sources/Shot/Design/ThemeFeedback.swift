import ShotCore
import SwiftUI

extension Theme {
    static let badgeFill = Color(light: Color(hex: 0x16161A).opacity(0.08), dark: .white.opacity(0.1))
    static let keycapEdge = Color(light: Color(hex: 0x16161A).opacity(0.12), dark: .white.opacity(0.14))
    static let progressTrack = Color(light: Color(hex: 0x16161A).opacity(0.08), dark: .white.opacity(0.12))
}

enum ThemeFieldKind {
    case text
    case search
}

extension View {
    func themeField(_ kind: ThemeFieldKind = .text, focused: Bool) -> some View {
        modifier(ThemeField(kind: kind, focused: focused))
    }
}

private struct ThemeField: ViewModifier {
    let kind: ThemeFieldKind
    let focused: Bool
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.control, style: .circular)
        content
            .textFieldStyle(.plain)
            .focusEffectDisabled()
            .foregroundStyle(isEnabled ? Theme.ink : Theme.disabledText)
            .padding(.horizontal, 8)
            .frame(minHeight: 24)
            .background(kind == .text ? Theme.group : Theme.fieldFill, in: shape)
            .modifier(FieldEdge(shape: shape, width: edgeWidth, color: edgeColor))
            .shadow(color: kind == .text && isEnabled ? restShadow : .clear, radius: 0.5, y: 1)
            .background {
                if focused, isEnabled {
                    FocusRing(shape: RoundedRectangle(cornerRadius: Theme.Radius.control + 4, style: .circular))
                        .padding(-4)
                }
            }
    }

    private var increased: Bool { contrast == .increased }

    private var edgeWidth: CGFloat {
        if increased { return 1 }
        guard kind == .text else { return 0 }
        return colorScheme == .dark ? 0.5 : 1
    }

    private var edgeColor: Color {
        if increased { return Theme.ink.opacity(0.6) }
        return isEnabled ? Theme.controlEdge : Theme.hairline
    }

    private var restShadow: Color { colorScheme == .dark ? .black.opacity(0.3) : Color(hex: 0x16161A).opacity(0.06) }
}

private struct FieldEdge<S: InsettableShape>: ViewModifier {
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

struct ThemeSearchField: View {
    let prompt: LocalizedStringResource
    @Binding var text: String
    var focus: FocusState<Bool>.Binding
    var tip: LocalizedStringResource?
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        HStack(spacing: 6) {
            field
                .modifier(OptionalTip(tip: tip))
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.scaled(12))
                        .foregroundStyle(Theme.tertiaryText)
                }
                .buttonStyle(.halo(radius: 7))
                .accessibilityLabel(Text("Clear search"))
            }
        }
        .themeField(.search, focused: focus.wrappedValue)
    }

    private var field: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.scaled(12, weight: .medium))
                .foregroundStyle(Theme.tertiaryText)
                .accessibilityHidden(true)
            TextField(text: $text, prompt: Text(verbatim: "")) {
                Text(prompt)
            }
            .font(Theme.body)
            .frame(maxWidth: .infinity)
            .background(alignment: .leading) {
                if text.isEmpty {
                    Text(prompt)
                        .font(Theme.body)
                        .foregroundStyle(contrast == .increased ? Theme.ink : Theme.tertiaryText)
                        .lineLimit(1)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .focused(focus)
        }
    }
}

private struct OptionalTip: ViewModifier {
    let tip: LocalizedStringResource?

    func body(content: Content) -> some View {
        if let tip {
            content.themeTip(tip)
        } else {
            content
        }
    }
}

struct TagChip: View {
    let name: String
    var color: Color?
    var isOn = false
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        HStack(spacing: 5) {
            if let color {
                Circle().fill(color).frame(width: 8, height: 8)
            }
            Text(verbatim: name).lineLimit(1)
        }
        .font(.scaled(11.5, weight: isOn ? .semibold : .regular))
        .foregroundStyle(Theme.ink)
        .padding(.leading, color == nil ? 9 : 7)
        .padding(.trailing, 9)
        .padding(.vertical, 3)
        .background(isOn ? Theme.selection.opacity(0.14) : Theme.fieldFill, in: Capsule())
        .modifier(FieldEdge(shape: Capsule(), width: isOn || contrast == .increased ? 1 : 0, color: isOn ? Theme.selection.opacity(contrast == .increased ? 1 : 0.35) : Theme.ink.opacity(0.6)))
        .contentShape(Capsule())
    }
}

struct ThemeBadge: View {
    enum Style {
        case quiet
        case strong
    }

    let text: String
    var style: Style = .quiet
    var dot: Color?
    var compact = false

    init(text: LocalizedStringResource, style: Style = .quiet, dot: Color? = nil, compact: Bool = false) {
        self.init(text: String(localized: text), style: style, dot: dot, compact: compact)
    }

    @_disfavoredOverload
    init<S: StringProtocol>(text: S, style: Style = .quiet, dot: Color? = nil, compact: Bool = false) {
        self.text = String(text)
        self.style = style
        self.dot = dot
        self.compact = compact
    }

    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        HStack(spacing: 4) {
            if let dot {
                Circle().fill(dot).frame(width: 6, height: 6)
            }
            Text(text)
                .tracking(style == .strong ? 0.4 : 0)
                .lineLimit(1)
        }
        .font(.scaled(compact ? 8 : 10.5, weight: style == .strong ? .bold : .semibold))
        .foregroundStyle(foreground)
        .padding(.horizontal, compact ? 3 : 7)
        .padding(.vertical, compact ? 0 : 2)
        .background(style == .strong ? Color(hex: 0x16161A) : Theme.badgeFill, in: RoundedRectangle(cornerRadius: Theme.Radius.tiny, style: .circular))
    }

    private var foreground: Color {
        if style == .strong { return .white }
        return contrast == .increased ? Theme.ink : Theme.secondaryText
    }
}

struct Keycap: View {
    let key: String

    init(_ key: String) {
        self.key = key
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.tiny, style: .circular)
        Text(verbatim: key)
            .font(Theme.keycap)
            .foregroundStyle(Theme.ink)
            .lineLimit(1)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .frame(minWidth: 18)
            .background(Theme.badgeFill, in: shape)
            .overlay(alignment: .bottom) {
                Rectangle().fill(Theme.keycapEdge).frame(height: 1)
            }
            .clipShape(shape)
            .fixedSize()
    }
}

struct ThemeProgressBar: View {
    let value: Double
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let fraction = min(max(value, 0), 1)
        Capsule()
            .fill(contrast == .increased ? Theme.ink.opacity(0.25) : Theme.progressTrack)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(Theme.ink)
                        .frame(width: max(proxy.size.width * fraction, fraction > 0 ? proxy.size.height : 0))
                }
            }
            .frame(height: 6)
            .animation(reduceMotion ? nil : .linear(duration: 0.2), value: fraction)
            .accessibilityRepresentation {
                ProgressView(value: fraction)
            }
    }
}

struct EmptyState<Actions: View>: View {
    let symbol: String
    let title: String
    var message: String?
    @ViewBuilder let actions: Actions

    init(symbol: String, title: LocalizedStringResource, message: LocalizedStringResource? = nil, @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        self.init(symbol: symbol, title: String(localized: title), message: message.map { String(localized: $0) }, actions: actions)
    }

    @_disfavoredOverload
    init<S: StringProtocol>(symbol: String, title: S, message: String? = nil, @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        self.symbol = symbol
        self.title = String(title)
        self.message = message
        self.actions = actions()
    }

    var body: some View {
        VStack(spacing: 8) {
            EmptyStateTile(symbol: symbol)
            Text(title)
                .font(.scaled(14, weight: .bold))
                .foregroundStyle(Theme.ink)
            if let message {
                Text(message)
                    .font(.scaled(12))
                    .foregroundStyle(Theme.tertiaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            actions
                .padding(.top, 4)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: 320)
        .padding(16)
        .accessibilityElement(children: .contain)
    }
}

private struct EmptyStateTile: View {
    let symbol: String
    @Environment(\.displayScale) private var scale

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.group, style: .circular)
        Image(systemName: symbol)
            .font(.system(size: 20, weight: .semibold))
            .foregroundStyle(Color(hex: 0x16161A))
            .frame(width: 44, height: 44)
            .background(Theme.accent, in: shape)
            .inkBorder(shape, width: 1.5)
            .background {
                shape.fill(Theme.line).offset(y: Theme.inkOffset(2, scale: scale))
            }
            .padding(.bottom, 2)
            .accessibilityHidden(true)
    }
}
