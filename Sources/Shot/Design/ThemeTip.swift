import AppKit
import Combine
import ShotCore
import SwiftUI

private struct HostsTipsKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var hostsTips: Bool {
        get { self[HostsTipsKey.self] }
        set { self[HostsTipsKey.self] = newValue }
    }
}

extension View {
    func themeTip(_ title: LocalizedStringResource, key: String? = nil, detail: LocalizedStringResource? = nil) -> some View {
        modifier(TipTrigger(title: String(localized: title), key: key, detail: detail.map { String(localized: $0) }))
    }

    @_disfavoredOverload
    func themeTip<S: StringProtocol>(_ title: S, key: String? = nil, detail: String? = nil) -> some View {
        modifier(TipTrigger(title: String(title), key: key, detail: detail))
    }

    func tipHost() -> some View {
        environment(\.hostsTips, true)
            .overlayPreferenceValue(TipKey.self) { tips in
                GeometryReader { proxy in
                    ForEach(tips.indices, id: \.self) { index in
                        TipBubble(tip: tips[index], proxy: proxy)
                    }
                }
                .allowsHitTesting(false)
            }
    }
}

private struct Tip {
    let title: String
    let key: String?
    let detail: String?
    let anchor: Anchor<CGRect>
}

private struct TipKey: SwiftUI.PreferenceKey {
    static let defaultValue: [Tip] = []

    static func reduce(value: inout [Tip], nextValue: () -> [Tip]) {
        value += nextValue()
    }
}

private struct TipTrigger: ViewModifier {
    let title: String
    let key: String?
    let detail: String?
    @Environment(\.hostsTips) private var hostsTips
    @State private var hovering = false
    @State private var dismissed = false
    @State private var shows = false
    @FocusState private var focused: Bool
    @Environment(\.appearsActive) private var appearsActive

    private var wanted: Bool { (hovering || (focused && appearsActive)) && !dismissed }

    func body(content: Content) -> some View {
        if hostsTips {
            content
                .accessibilityHint(Text(detail ?? title))
                .focused($focused)
                .onHover(perform: hover)
                .onDisappear { hover(false) }
                .onReceive(TipClock.shared.dismissals) {
                    if hovering || focused {
                        dismissed = true
                    }
                }
                .onChange(of: focused) { _, isFocused in
                    if isFocused || !hovering {
                        dismissed = false
                    }
                }
                .task(id: wanted) {
                    guard wanted else {
                        shows = false
                        return
                    }
                    try? await Task.sleep(for: TipClock.shared.timing.delay)
                    guard !Task.isCancelled else {
                        return
                    }
                    shows = true
                    TipClock.shared.timing.shown()
                }
                .anchorPreference(key: TipKey.self, value: .bounds) { shows ? [Tip(title: title, key: key, detail: detail, anchor: $0)] : [] }
        } else {
            content.help([key.map { "\(title) (\($0))" } ?? title, detail].compactMap(\.self).joined(separator: "\n"))
        }
    }

    private func hover(_ inside: Bool) {
        guard inside != hovering else {
            return
        }
        hovering = inside
        if inside {
            TipClock.shared.timing.entered(at: .now)
        } else {
            if !focused {
                dismissed = false
            }
            TipClock.shared.timing.left(at: .now)
        }
    }
}

@MainActor
private final class TipClock {
    static let shared = TipClock()

    var timing = TipTiming()
    let dismissals = PassthroughSubject<Void, Never>()

    private init() {
        NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown]) { [dismissals] event in
            dismissals.send()
            return event
        }
    }
}

private struct TipBubble: View {
    private static let maxWidth: CGFloat = 280
    private static let gap: CGFloat = 6
    private static let margin: CGFloat = 8

    let tip: Tip
    let proxy: GeometryProxy

    var body: some View {
        let target = proxy[tip.anchor]
        let bounds = proxy.size
        let leading = target.midX < bounds.width / 2
        let below = target.maxY + 80 < bounds.height
        let minX = leading
            ? min(max(target.minX, Self.margin), bounds.width - Self.maxWidth - Self.margin)
            : max(min(target.maxX, bounds.width - Self.margin), Self.maxWidth + Self.margin) - Self.maxWidth
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                Text(tip.title).font(Theme.small).foregroundStyle(Theme.ink)
                if let key = tip.key {
                    Keycap(key)
                }
            }
            if let detail = tip.detail {
                Text(detail).font(.scaled(12)).foregroundStyle(Theme.tertiaryText)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .depth(.float, fill: Theme.group, radius: Theme.Radius.control)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: Self.maxWidth, height: 0, alignment: Alignment(horizontal: leading ? .leading : .trailing, vertical: below ? .top : .bottom))
        .position(x: minX + Self.maxWidth / 2, y: below ? target.maxY + Self.gap : target.minY - Self.gap)
    }
}
