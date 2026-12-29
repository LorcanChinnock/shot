import AppKit
import ShotCore
import SwiftUI

struct ThemeMenuItem {
    let title: String
    var symbol: String?
    var shortcut: String?
    var isSelected = false
    var isEnabled = true
    var isAvailable: () -> Bool = { true }
    let action: () -> Void
}

enum ThemeMenuEntry {
    case button(ThemeMenuItem)
    case header(String)
    case divider

    static func item(_ title: LocalizedStringResource, symbol: String? = nil, shortcut: String? = nil, selected: Bool = false, enabled: Bool = true, action: @escaping () -> Void) -> Self {
        item(String(localized: title), symbol: symbol, shortcut: shortcut, selected: selected, enabled: enabled, action: action)
    }

    @_disfavoredOverload
    static func item<S: StringProtocol>(_ title: S, symbol: String? = nil, shortcut: String? = nil, selected: Bool = false, enabled: Bool = true, action: @escaping () -> Void) -> Self {
        .button(ThemeMenuItem(title: String(title), symbol: symbol, shortcut: shortcut, isSelected: selected, isEnabled: enabled, action: action))
    }

    func shown(when isAvailable: @escaping () -> Bool) -> Self {
        guard case .button(var item) = self else {
            return self
        }
        item.isAvailable = isAvailable
        return .button(item)
    }

    fileprivate var isAvailable: Bool {
        if case .button(let item) = self {
            return item.isAvailable()
        }
        return true
    }

    fileprivate var pickable: ThemeMenuItem? {
        if case .button(let item) = self, item.isEnabled {
            return item
        }
        return nil
    }
}

struct ThemeDropdown<Label: View>: View {
    let title: LocalizedStringResource
    let entries: [ThemeMenuEntry]
    @ViewBuilder let label: Label
    @State private var menu = DropdownMenu()

    var body: some View {
        Button {
            menu.open(String(localized: title), entries.filter(\.isAvailable))
        } label: {
            label
        }
        .background(ViewAnchor { menu.anchor = $0 })
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(selectedTitle ?? ""))
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Text("Opens a menu"))
        .onDisappear { menu.close() }
    }

    private var selectedTitle: String? {
        entries.lazy.compactMap { entry in
            if case .button(let item) = entry, item.isSelected {
                return item.title
            }
            return nil
        }.first
    }
}

struct ThemePopUp: View {
    let title: LocalizedStringResource
    let entries: [ThemeMenuEntry]
    let value: String
    var maxWidth: CGFloat?
    var truncation: Text.TruncationMode = .tail

    var body: some View {
        ThemeDropdown(title: title, entries: entries) {
            HStack(spacing: 10) {
                Text(value).lineLimit(1).truncationMode(truncation)
                    .frame(maxWidth: maxWidth, alignment: .leading)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.scaled(9, weight: .bold))
                    .foregroundStyle(ContrastAware(standard: Theme.secondaryText, increased: Theme.ink))
            }
        }
        .buttonStyle(ThemeButtonStyle(.popUp))
        .fixedSize(horizontal: maxWidth == nil, vertical: true)
    }
}

struct ViewAnchor: NSViewRepresentable {
    let found: (NSView) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = AnchorView()
        found(view)
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        found(nsView)
    }

    private final class AnchorView: NSView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}

@MainActor @Observable
private final class DropdownState {
    var entries: [ThemeMenuEntry] = []
    var highlighted: Int?
}

@MainActor
private final class DropdownMenu {
    private static let gap = Theme.minGap + 3
    private static let typeAheadPause: TimeInterval = 1

    weak var anchor: NSView?
    private let state = DropdownState()
    private var panel: NSPanel?
    private var monitor: Any?
    private var observers: [NSObjectProtocol] = []
    private var typed = ""
    private var lastTyped = Date.distantPast
    private var title = ""

    func open(_ title: String, _ entries: [ThemeMenuEntry]) {
        guard panel == nil, let window = anchor?.window else {
            return
        }
        self.title = title
        state.entries = entries
        state.highlighted = entries.firstIndex { entry in
            if case .button(let item) = entry {
                return item.isSelected && item.isEnabled
            }
            return false
        }
        typed = ""

        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 800, height: 800), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isReleasedWhenClosed = false
        let screenHeight = window.screen?.visibleFrame.height ?? 800
        let list = DropdownList(title: title, state: state, minWidth: anchor?.bounds.width ?? 0, maxHeight: screenHeight - Self.gap * 2, pick: { [weak self] in self?.pick($0) }, resize: { [weak self] in self?.place($0) })
        panel.contentView = NSView(hosting: list)
        self.panel = panel
        panel.contentView?.layoutSubtreeIfNeeded()
        window.addChildWindow(panel, ordered: .above)

        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel]) { [weak self] event in
            guard let self else {
                return event
            }
            return handle(event)
        }
        announceHighlight(opening: true)
        let center = NotificationCenter.default
        for (name, object) in [(NSWindow.didResignKeyNotification, window as AnyObject), (NSWindow.willCloseNotification, window), (NSApplication.didResignActiveNotification, NSApp)] {
            observers.append(center.addObserver(forName: name, object: object, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.close()
                }
            })
        }
    }

    func close() {
        guard let panel else {
            return
        }
        panel.parent?.removeChildWindow(panel)
        panel.orderOut(nil)
        self.panel = nil
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
    }

    private func place(_ size: CGSize) {
        guard let panel, let anchor, let window = anchor.window else {
            return
        }
        let rect = window.convertToScreen(anchor.convert(anchor.bounds, to: nil))
        let visible = window.screen?.visibleFrame ?? rect.insetBy(dx: -size.width, dy: -size.height)
        let origin = Dropdown.origin(size: size, anchor: rect, visible: visible, gap: Self.gap)
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        panel.invalidateShadow()
    }

    private func pick(_ index: Int) {
        guard let item = state.entries[index].pickable else {
            return
        }
        close()
        afterCurrentEvent(item.action)
    }

    private func afterCurrentEvent(_ action: @escaping () -> Void) {
        Task { action() }
    }

    private func handle(_ event: NSEvent) -> NSEvent? {
        guard event.type == .keyDown else {
            if event.window === panel {
                return event
            }
            close()
            return event.type == .scrollWheel ? event : nil
        }
        if !event.modifierFlags.intersection([.command, .control, .option]).isEmpty {
            close()
            return event
        }
        let pickable = state.entries.map { $0.pickable != nil }
        switch event.key {
        case .downArrow:
            state.highlighted = Dropdown.step(from: state.highlighted, by: 1, pickable: pickable)
            announceHighlight()
        case .upArrow:
            state.highlighted = Dropdown.step(from: state.highlighted, by: -1, pickable: pickable)
            announceHighlight()
        case .returnKey, .keypadEnter, .space:
            if let highlighted = state.highlighted {
                pick(highlighted)
            } else {
                close()
            }
        case .escape:
            close()
        default:
            typeAhead(event.charactersIgnoringModifiers ?? "")
        }
        return nil
    }

    private func typeAhead(_ characters: String) {
        guard characters.unicodeScalars.allSatisfy(CharacterSet.alphanumerics.contains) else {
            return
        }
        let now = Date()
        typed = now.timeIntervalSince(lastTyped) < Self.typeAheadPause ? typed + characters : characters
        lastTyped = now
        let titles = state.entries.map { $0.pickable?.title }
        if let match = Dropdown.match(typed, titles: titles, from: state.highlighted) {
            state.highlighted = match
            announceHighlight()
        }
    }

    private func announceHighlight(opening: Bool = false) {
        let row = state.highlighted.flatMap { state.entries[$0].pickable }
        var parts: [String] = []
        if opening {
            parts.append(String(localized: "\(title) menu"))
        }
        if let row {
            parts.append(row.isSelected ? String(localized: "\(row.title), checked") : row.title)
        }
        guard !parts.isEmpty, let element = anchor ?? panel else {
            return
        }
        NSAccessibility.post(element: element, notification: .announcementRequested, userInfo: [
            .announcement: parts.joined(separator: ", "),
            .priority: NSAccessibilityPriorityLevel.high.rawValue,
        ])
    }
}

private struct DropdownList: View {
    private static let inset: CGFloat = 5

    let title: String
    let state: DropdownState
    let minWidth: CGFloat
    let maxHeight: CGFloat
    let pick: (Int) -> Void
    let resize: (CGSize) -> Void
    @State private var contentSize = CGSize.zero

    private var rowsHeight: CGFloat {
        maxHeight - Self.inset * 2
    }

    var body: some View {
        let hasSymbols = state.entries.contains { entry in
            if case .button(let item) = entry {
                return item.symbol != nil
            }
            return false
        }
        let overflows = contentSize.height > rowsHeight
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(state.entries.indices, id: \.self) { index in
                        switch state.entries[index] {
                        case .button(let item):
                            DropdownRow(item: item, hasSymbols: hasSymbols, highlighted: state.highlighted == index) {
                                pick(index)
                            }
                            .onHover { inside in
                                if inside, item.isEnabled {
                                    state.highlighted = index
                                }
                            }
                        case .header(let header):
                            Text(header)
                                .font(.scaled(11, weight: .semibold))
                                .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
                                .padding(.horizontal, 10)
                                .padding(.top, 4)
                                .padding(.bottom, 2)
                        case .divider:
                            Rectangle().fill(ContrastAware(standard: Theme.separator, increased: Theme.ink.opacity(0.6)))
                                .frame(height: 1)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                        }
                    }
                }
                .onGeometryChange(for: CGSize.self) { $0.size } action: { contentSize = $0 }
                .padding(.trailing, overflows ? SystemScroller.shared.overlayRoom : 0)
            }
            .frame(width: contentSize.width > 0 ? contentSize.width + (overflows ? SystemScroller.shared.width : 0) : nil,
                   height: contentSize.height > 0 ? min(contentSize.height, rowsHeight) : nil)
            .onChange(of: state.highlighted) { _, index in
                if let index {
                    proxy.scrollTo(index)
                }
            }
            .onAppear {
                if let index = state.highlighted {
                    proxy.scrollTo(index, anchor: .center)
                }
            }
        }
        .padding(Self.inset)
        .frame(minWidth: minWidth, alignment: .leading)
        .modifier(MenuSurface())
        .fixedSize()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(title))
        .onGeometryChange(for: CGSize.self) { $0.size } action: { resize($0) }
    }
}

private struct MenuSurface: ViewModifier {
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.group, style: .circular)
        let edge = contrast == .increased ? Theme.ink.opacity(0.6) : Color(light: .black.opacity(0.2), dark: .white.opacity(0.14))
        content
            .background(Theme.group, in: shape)
            .inkBorder(shape, width: contrast == .increased ? 1 : 0.5, color: edge)
    }
}

private struct DropdownRow: View {
    let item: ThemeMenuItem
    let hasSymbols: Bool
    let highlighted: Bool
    let action: () -> Void

    private var lit: Bool { highlighted && item.isEnabled }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if hasSymbols {
                    Image(systemName: item.symbol ?? "")
                        .font(.scaled(12, weight: .medium))
                        .frame(width: 16)
                }
                Text(item.title)
                    .font(Theme.body)
                    .lineLimit(1)
                Spacer(minLength: 16)
                if let shortcut = item.shortcut {
                    Text(shortcut)
                        .font(Theme.mono)
                        .foregroundStyle(highlighted ? AnyShapeStyle(Theme.ink) : AnyShapeStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink)))
                }
                Image(systemName: "checkmark")
                    .font(.scaled(11, weight: .semibold))
                    .opacity(item.isSelected ? 1 : 0)
            }
            .foregroundStyle(item.isEnabled ? AnyShapeStyle(Theme.ink) : AnyShapeStyle(Theme.disabledText))
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
            .inkOnFill(lit ? Theme.accent : nil)
            .background {
                if lit {
                    let shape = RoundedRectangle(cornerRadius: Theme.Radius.control, style: .circular)
                    shape.fill(Theme.accent)
                        .inkBorder(shape, width: 1, color: Color(hex: 0x16161A).opacity(0.4))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!item.isEnabled)
        .accessibilityAddTraits(item.isSelected ? .isSelected : [])
    }
}
