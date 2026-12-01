import SwiftUI

extension Theme {
    static let sidePanel = Color(light: Color(hex: 0xF1EFEA), dark: Color(hex: 0x242427))
}

extension View {
    func sidePanel(width: CGFloat) -> some View {
        modifier(SidePanelSurface(width: width))
    }
}

private struct SidePanelSurface: ViewModifier {
    let width: CGFloat

    func body(content: Content) -> some View {
        content
            .frame(width: width)
            .frame(maxHeight: .infinity)
            .background(Theme.sidePanel, ignoresSafeAreaEdges: [])
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(ContrastAware(standard: Theme.hairline, increased: Theme.ink.opacity(0.6)))
                    .frame(width: 1)
                    .accessibilityHidden(true)
            }
    }
}

struct PanelLinkStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorSchemeContrast) private var contrast

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.scaled(12, weight: .medium))
            .foregroundStyle(isEnabled ? (contrast == .increased ? Theme.ink : Theme.accentText) : Theme.disabledText)
            .opacity(configuration.isPressed ? 0.6 : 1)
            .padding(.vertical, 2)
            .contentShape(Rectangle())
    }
}

extension Text {
    @MainActor func panelHeading() -> some View {
        font(.scaled(11.5, weight: .semibold))
            .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
            .accessibilityAddTraits(.isHeader)
    }
}

struct PanelSliderRow<Accessory: View>: View {
    let name: LocalizedStringResource
    let value: Double
    let range: ClosedRange<Double>
    let defaultValue: Double?
    let shown: String
    let width: CGFloat
    let set: (Double) -> Void
    let editing: (Bool) -> Void
    @ViewBuilder var accessory: Accessory

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(name)
                    .font(.scaled(12, weight: .semibold))
                    .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
                    .accessibilityHidden(true)
                Spacer(minLength: 8)
                Text(verbatim: shown)
                    .font(.scaled(12, tabular: true))
                    .foregroundStyle(Theme.ink)
                    .accessibilityHidden(true)
                accessory
            }
            ThemeSlider(value: Binding(get: { value }, set: { set($0) }), range: range, width: width, defaultValue: defaultValue, onEditingChanged: editing)
                .frame(height: 18)
                .accessibilityLabel(Text(name))
                .accessibilityValue(Text(verbatim: shown))
        }
    }
}

extension PanelSliderRow where Accessory == EmptyView {
    init(
        name: LocalizedStringResource, value: Double, range: ClosedRange<Double>, defaultValue: Double?, shown: String,
        width: CGFloat, set: @escaping (Double) -> Void, editing: @escaping (Bool) -> Void
    ) {
        self.init(
            name: name, value: value, range: range, defaultValue: defaultValue, shown: shown, width: width, set: set, editing: editing
        ) { EmptyView() }
    }
}
