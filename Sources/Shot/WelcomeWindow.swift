import AppKit
import os
import ServiceManagement
import ShotCore
import SwiftUI

private let log = Logger.shot("welcome")

@MainActor
enum WelcomeWindow {
    static func size(_ textSize: TextSize) -> NSSize {
        let scale = CGFloat(textSize.scale)
        return NSSize(width: (808 * scale).rounded(), height: (548 * scale).rounded())
    }

    private static var window: NSWindow?
    private static var model: WelcomeModel?
    private static var closeObserver: NSObjectProtocol?

    static var isOpen: Bool { window != nil }

    static var progress: OnboardingProgress {
        OnboardingProgress(rawValue: UserDefaults.standard.string(forKey: PreferenceKey.onboarding) ?? "") ?? .done
    }

    static func loadProgress() {
        let saved = Bundle.main.bundleIdentifier.flatMap(UserDefaults.standard.persistentDomain(forName:)) ?? [:]
        let progress = OnboardingProgress(saved: saved[PreferenceKey.onboarding] as? String, hasSavedSettings: Preferences.hasSavedSettings(saved.keys))
        UserDefaults.standard.set(progress.rawValue, forKey: PreferenceKey.onboarding)
        log.notice("Onboarding: \(progress.rawValue, privacy: .public)")
    }

    static func showIfNeeded() {
        let steps = progress.steps(hasPermission: Permissions.hasScreenCapture, hasAccessibility: Permissions.hasAccessibility)
        if !steps.isEmpty {
            show(steps, replay: false)
        }
    }

    static func showAgain() {
        show(OnboardingProgress.replaySteps(hasPermission: Permissions.hasScreenCapture, hasAccessibility: Permissions.hasAccessibility), replay: true)
    }

    static func captureFinished() {
        guard let model, let window, model.step == .tryIt, !model.captured else {
            return
        }
        model.captured = true
        GlassWindow.present(window)
    }

    private static func show(_ steps: [OnboardingStep], replay: Bool) {
        if let window {
            GlassWindow.present(window)
            return
        }
        let model = WelcomeModel(steps: steps, replay: replay)
        let window = GlassWindow.make(size: size(Preferences().textSize), title: String(localized: "Welcome to Shot")) { WelcomeView(model: model) }
        self.model = model
        self.window = window
        closeObserver = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { _ in
            MainActor.assumeIsolated { closed() }
        }
        GlassWindow.present(window)
    }

    static func close() {
        window?.close()
    }

    private static func closed() {
        if let model {
            model.stop()
            if !model.replay, model.step == .setup, progress == .new {
                SystemShortcuts.useShot(false)
                markDone()
                log.notice("Welcome closed at setup; macOS keeps its screenshot keys")
            }
        }
        if let closeObserver {
            NotificationCenter.default.removeObserver(closeObserver)
        }
        closeObserver = nil
        model = nil
        window = nil
    }

    fileprivate static func markDone() {
        UserDefaults.standard.set(OnboardingProgress.done.rawValue, forKey: PreferenceKey.onboarding)
    }
}

@MainActor
@Observable
private final class WelcomeModel {
    let steps: [OnboardingStep]
    let replay: Bool
    var index = 0
    var hasPermission = Permissions.hasScreenCapture
    var hasAccessibility = Permissions.hasAccessibility
    var visitedSettings = Permissions.requestedScreenCapture
    var requestedAccess = Permissions.requestedScreenCapture
    var usesSystemKeys: Bool
    var opensAtLogin: Bool
    var captured = false
    @ObservationIgnored private var permissionCheck: Task<Void, Never>?

    var step: OnboardingStep { steps[index] }

    init(steps: [OnboardingStep], replay: Bool) {
        self.steps = steps
        self.replay = replay
        usesSystemKeys = replay ? Preferences().replacesSystemScreenshots : true
        opensAtLogin = replay ? SMAppService.mainApp.status == .enabled : true
        if steps.contains(where: { $0 == .permission || $0 == .accessibility }) {
            permissionCheck = Task { [weak self] in
                while !Task.isCancelled, let self {
                    try? await Task.sleep(for: .seconds(1))
                    self.hasPermission = Permissions.hasScreenCapture
                    self.hasAccessibility = Permissions.hasAccessibility
                }
            }
        }
    }

    func stop() {
        permissionCheck?.cancel()
    }

    var canGoBack: Bool { index > 0 }

    func back() {
        if canGoBack {
            index -= 1
        }
    }

    func next() {
        if index < steps.count - 1 {
            index += 1
        } else {
            WelcomeWindow.close()
        }
    }

    func finishSetup() {
        SystemShortcuts.useShot(usesSystemKeys)
        let service = SMAppService.mainApp
        if opensAtLogin != (service.status == .enabled) {
            do {
                if opensAtLogin {
                    try service.register()
                } else {
                    try service.unregister()
                }
            } catch {
                log.error("Open at login failed: \(error.localizedDescription, privacy: .public)")
                Toast.error("Couldn't change whether Shot opens at login. Restart your Mac and try again, or change it in System Settings › General › Login Items.")
            }
        }
        WelcomeWindow.markDone()
        next()
    }
}

private struct WelcomeView: View {
    let model: WelcomeModel

    var body: some View {
        Group {
            switch model.step {
            case .permission: PermissionStep(model: model)
            case .accessibility: AccessibilityStep(model: model)
            case .setup: SetupStep(model: model)
            case .tryIt: TryItStep(model: model)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(alignment: .top) {
            StepIndicator(items: OnboardingIndicatorItem.items(steps: model.steps, current: model.index, finished: model.step == .tryIt && model.captured))
                .frame(height: GlassWindow.titlebarHeight)
        }
    }
}

private struct StepPage<Content: View, Picture: View, Leading: View, Trailing: View>: View {
    let model: WelcomeModel
    let title: LocalizedStringResource
    let subtitle: LocalizedStringResource
    @ViewBuilder let content: Content
    @ViewBuilder let picture: Picture
    @ViewBuilder var leading: Leading
    @ViewBuilder let trailing: Trailing
    @AccessibilityFocusState private var titleFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 40) {
                VStack(alignment: .leading, spacing: 14) {
                    Text(title)
                        .font(Theme.display)
                        .tracking(-0.56)
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityFocused($titleFocused)
                    Text(subtitle)
                        .font(.scaled(14))
                        .lineSpacing(3)
                        .foregroundStyle(ContrastAware(standard: Theme.secondaryText, increased: Theme.ink))
                        .fixedSize(horizontal: false, vertical: true)
                    content
                        .padding(.top, 10)
                }
                .padding(.top, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                picture
                    .frame(width: 300)
                    .frame(maxHeight: .infinity)
                    .accessibilityHidden(true)
            }
            .padding(.top, GlassWindow.titlebarHeight + 22)
            .padding(.horizontal, 48)
            .frame(maxHeight: .infinity, alignment: .top)
            HStack(spacing: 8) {
                if model.canGoBack {
                    Button("Back") { model.back() }
                        .buttonStyle(ThemeButtonStyle(.plain, large: true))
                        .fixedSize()
                }
                leading
                Spacer(minLength: 12)
                trailing
            }
            .padding(.horizontal, 28)
            .padding(.top, 18)
            .padding(.bottom, 24)
        }
        .onAppear { titleFocused = true }
    }
}

extension StepPage where Leading == EmptyView {
    init(
        model: WelcomeModel,
        title: LocalizedStringResource,
        subtitle: LocalizedStringResource,
        @ViewBuilder content: () -> Content,
        @ViewBuilder picture: () -> Picture,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.init(model: model, title: title, subtitle: subtitle, content: content, picture: picture, leading: { EmptyView() }, trailing: trailing)
    }
}

private struct PermissionStep: View {
    let model: WelcomeModel

    private var title: LocalizedStringResource {
        if model.hasPermission {
            "Access granted"
        } else if model.visitedSettings {
            "Relaunch to finish"
        } else {
            "One permission to go"
        }
    }

    private var subtitle: LocalizedStringResource {
        if model.hasPermission {
            "Relaunch Shot to start capturing."
        } else if model.visitedSettings {
            "Once Shot is on in System Settings, macOS applies it after a relaunch."
        } else {
            "macOS requires Screen Recording access for every capture."
        }
    }

    var body: some View {
        StepPage(model: model, title: title, subtitle: subtitle) {
            if !model.hasPermission {
                SettingsCard {
                    Instruction(number: 1, text: model.requestedAccess ? "Open System Settings." : "Click Grant, or open System Settings.")
                    Instruction(number: 2, text: "Turn on Shot under Screen & System Audio Recording.")
                    Instruction(number: 3, text: "Relaunch Shot.")
                }
            }
        } picture: {
            PermissionPicture(list: "Screen & System Audio Recording", isOn: model.hasPermission)
        } leading: {
            if !model.hasPermission {
                Button("Open System Settings") {
                    Permissions.openSettings()
                    model.visitedSettings = true
                }
                .buttonStyle(ThemeButtonStyle(large: true))
                .fixedSize()
            }
        } trailing: {
            let canAsk = !model.hasPermission && !model.requestedAccess
            let asksFirst = canAsk && !model.visitedSettings
            if canAsk, !asksFirst {
                grantButton(.secondary)
            }
            Button("Relaunch") { Permissions.relaunch() }
                .buttonStyle(ThemeButtonStyle(asksFirst ? .secondary : .main, large: true))
                .keyboardShortcut(asksFirst ? nil : .defaultAction)
                .fixedSize()
            if asksFirst {
                grantButton(.main)
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    private func grantButton(_ kind: ThemeButtonStyle.Kind) -> some View {
        Button("Grant") {
            Permissions.requestScreenCapture(keepsExistingGrant: model.visitedSettings)
            model.requestedAccess = true
            model.visitedSettings = true
        }
        .buttonStyle(ThemeButtonStyle(kind, large: true))
        .fixedSize()
    }
}

private struct AccessibilityStep: View {
    let model: WelcomeModel

    var body: some View {
        StepPage(
            model: model,
            title: model.hasAccessibility ? "Browser pages are ready" : "Capture just the web page",
            subtitle: model.hasAccessibility
                ? "Shot can now find the page in a browser window. Turn on Capture only the page in browser windows in Settings to use it."
                : "Capturing only the page in a browser window needs Accessibility access to find where the browser shows its page. Skip it if you'll capture whole windows."
        ) {
            if !model.hasAccessibility {
                SettingsCard {
                    Instruction(number: 1, text: "Click Grant, then Open System Settings.")
                    Instruction(number: 2, text: "Turn on Shot under Accessibility.")
                }
            }
        } picture: {
            PermissionPicture(list: "Accessibility", isOn: model.hasAccessibility)
        } trailing: {
            if model.hasAccessibility {
                Button("Continue") { model.next() }
                    .buttonStyle(ThemeButtonStyle(.main, large: true))
                    .keyboardShortcut(.defaultAction)
                    .fixedSize()
            } else {
                Button("Skip") { model.next() }
                    .buttonStyle(ThemeButtonStyle(.plain, large: true))
                    .fixedSize()
                Button("Grant") { Permissions.requestAccessibility() }
                    .buttonStyle(ThemeButtonStyle(.main, large: true))
                    .keyboardShortcut(.defaultAction)
                    .fixedSize()
            }
        }
    }
}

private struct SetupStep: View {
    @Bindable var model: WelcomeModel

    private var ownKeys: String {
        let keys = [ShotAction.screenshot, .record].compactMap { $0.defaultCombo(replacingSystemScreenshots: false)?.displayString }
        return keys.formatted(.list(type: .and))
    }

    private var keysSubtitle: LocalizedStringResource {
        model.usesSystemKeys
            ? "macOS gets its screenshot keys back when Shot quits."
            : "macOS keeps its shortcuts, and Shot uses \(ownKeys) instead."
    }

    var body: some View {
        StepPage(model: model, title: "Make it yours", subtitle: "Two choices. You can change both later in Settings.") {
            SettingsCard {
                ToggleRow(title: "Use Shot for ⇧⌘4 and ⇧⌘5", subtitle: keysSubtitle, isOn: $model.usesSystemKeys)
                ToggleRow(title: "Open Shot at login", subtitle: "So your shortcuts work after a restart.", isOn: $model.opensAtLogin)
            }
        } picture: {
            ShortcutPicture(usesSystemKeys: model.usesSystemKeys)
        } trailing: {
            Button("Continue") { model.finishSetup() }
                .buttonStyle(ThemeButtonStyle(.main, large: true))
                .keyboardShortcut(.defaultAction)
                .fixedSize()
        }
    }
}

private struct TryItStep: View {
    let model: WelcomeModel
    @Environment(\.textSize) private var textSize

    var body: some View {
        let prefs = Preferences()
        let area = prefs.hotkey(for: .screenshot)
        if model.captured {
            StepPage(model: model, title: "That's it", subtitle: "A few more things worth knowing.") {
                SettingsCard {
                    Tip(symbol: "macwindow", text: "Press Tab while you pick an area to choose a window or the full screen instead.")
                    if let record = prefs.hotkey(for: .record) {
                        Tip(symbol: "record.circle", text: "\(record.displayString) records the screen the same way.")
                    }
                    if prefs.quickAccessAfterCapture {
                        Tip(symbol: "rectangle.on.rectangle", text: "Drag the card in the corner into any app, or click the pencil to annotate.")
                    }
                    Tip(symbol: "menubar.rectangle", text: "Everything else is in the Shot icon in the menu bar.")
                }
            } picture: {
                TryItPicture(keys: area?.keycaps, captured: true)
            } trailing: {
                Button("Done") { WelcomeWindow.close() }
                    .buttonStyle(ThemeButtonStyle(.main, large: true))
                    .keyboardShortcut(.defaultAction)
                    .fixedSize()
            }
        } else {
            StepPage(model: model, title: "Try it", subtitle: "Take your first screenshot.") {
                SettingsCard {
                    Group {
                        if let area {
                            Text("Press \(Text(area.displayString).font(Theme.label.resolved(textSize))), then drag out any area.")
                        } else {
                            Text("Click the Shot icon in the menu bar, then Screenshot, and drag out any area.")
                        }
                    }
                    .font(Theme.body)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
                    .padding(.horizontal, 14)
                }
            } picture: {
                TryItPicture(keys: area?.keycaps, captured: false)
            } trailing: {
                Button("Skip") { WelcomeWindow.close() }
                    .buttonStyle(ThemeButtonStyle(.plain, large: true))
                    .fixedSize()
            }
        }
    }
}

private struct Instruction: View {
    let number: Int
    let text: LocalizedStringResource

    var body: some View {
        HStack(spacing: 12) {
            Text(number, format: .number)
                .font(.scaled(11, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(width: 20, height: 20)
                .background(Theme.fieldFill, in: Circle())
                .accessibilityHidden(true)
            Text(text)
                .font(Theme.body)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 9)
        .padding(.horizontal, 14)
        .accessibilityElement(children: .combine)
    }
}

private struct Tip: View {
    let symbol: String
    let text: LocalizedStringResource

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: symbol)
                .font(.scaled(13, weight: .medium))
                .foregroundStyle(Theme.ink.opacity(0.85))
                .frame(width: 18)
                .accessibilityHidden(true)
            Text(text)
                .font(Theme.body)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 9)
        .padding(.horizontal, 14)
    }
}

private struct StepIndicator: View {
    let items: [OnboardingIndicatorItem]

    private var summary: String {
        guard let index = items.firstIndex(where: { $0.state == .current }) ?? items.indices.last else {
            return ""
        }
        return String(localized: "Step \(index + 1) of \(items.count): \(items[index].step.name)")
    }

    var body: some View {
        HStack(spacing: 10) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                if index > 0 {
                    Rectangle().fill(Theme.faint(0.2)).frame(width: 24, height: 1.5)
                }
                StepIndicatorItem(number: index + 1, item: item)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(summary))
    }
}

private struct StepIndicatorItem: View {
    let number: Int
    let item: OnboardingIndicatorItem

    var body: some View {
        HStack(spacing: 6) {
            mark.frame(width: 18, height: 18)
            Text(item.step.name)
                .font(.scaled(12, weight: item.state == .current ? .semibold : .regular))
                .foregroundStyle(labelColor)
                .lineLimit(1)
                .fixedSize()
        }
    }

    private var labelColor: AnyShapeStyle {
        switch item.state {
        case .current: AnyShapeStyle(Theme.ink)
        case .done: AnyShapeStyle(ContrastAware(standard: Theme.secondaryText, increased: Theme.ink))
        case .upcoming: AnyShapeStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
        }
    }

    @ViewBuilder
    private var mark: some View {
        switch item.state {
        case .done:
            Image(systemName: "checkmark")
                .font(.system(size: 9, weight: .heavy))
                .foregroundStyle(Theme.window)
                .frame(width: 18, height: 18)
                .background(Theme.ink, in: Circle())
        case .current:
            Text(number, format: .number)
                .font(.system(size: 10.5, weight: .heavy))
                .foregroundStyle(Color(hex: 0x16161A))
                .frame(width: 18, height: 18)
                .background(Theme.accent, in: Circle())
                .inkBorder(Circle(), width: 1.5)
        case .upcoming:
            Text(number, format: .number)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
                .frame(width: 18, height: 18)
                .inkBorder(Circle(), width: 1.5, color: Theme.ink.opacity(0.25))
        }
    }
}

extension OnboardingStep {
    fileprivate var name: String {
        switch self {
        case .permission: String(localized: "Permission")
        case .accessibility: String(localized: "Browser pages")
        case .setup: String(localized: "Shortcuts")
        case .tryIt: String(localized: "Try it")
        }
    }
}

private struct BigKeycap: View {
    let label: String
    @Environment(\.displayScale) private var scale

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .circular)
        Text(label)
            .font(.system(size: 26, weight: .semibold))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 14)
            .frame(minWidth: 64, minHeight: 64)
            .background(Theme.group, in: shape)
            .inkBorder(shape, width: 1.5)
            .background {
                shape.fill(Theme.line).offset(y: Theme.inkOffset(4, scale: scale))
            }
            .padding(.bottom, 4)
    }
}

private struct BigKeycaps: View {
    let keys: [String]

    var body: some View {
        HStack(spacing: 10) {
            ForEach(Array(keys.enumerated()), id: \.offset) { _, key in
                BigKeycap(label: key)
            }
        }
    }
}

private struct PictureLine: View {
    let keys: String
    let text: String

    var body: some View {
        HStack(spacing: 10) {
            Text(verbatim: keys)
                .font(.scaled(12, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .fixedSize()
                .frame(minWidth: 52, minHeight: 30)
                .background(Theme.controlFill, in: RoundedRectangle(cornerRadius: Theme.Radius.group, style: .circular))
            Text(text)
                .font(.scaled(13))
                .foregroundStyle(ContrastAware(standard: Theme.secondaryText, increased: Theme.ink))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: 260, alignment: .leading)
    }
}

private struct ShortcutPicture: View {
    let usesSystemKeys: Bool

    private func combo(_ action: ShotAction) -> KeyCombo? {
        action.defaultCombo(replacingSystemScreenshots: usesSystemKeys)
    }

    private var screenshotLine: String {
        let prefs = Preferences()
        return switch (prefs.copyAfterCapture, prefs.saveAfterCapture) {
        case (true, true): String(localized: "Screenshot, copied and saved")
        case (true, false): String(localized: "Screenshot, copied")
        case (false, true): String(localized: "Screenshot, saved")
        case (false, false): String(localized: "Screenshot of any area")
        }
    }

    var body: some View {
        let screenshot = combo(.screenshot)
        let record = combo(.record)
        VStack(alignment: .leading, spacing: 22) {
            if let screenshot {
                BigKeycaps(keys: screenshot.keycaps)
            }
            VStack(alignment: .leading, spacing: 10) {
                if let screenshot {
                    PictureLine(keys: screenshot.displayString, text: screenshotLine)
                }
                if let record {
                    PictureLine(keys: record.displayString, text: String(localized: "Screen recording"))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct PermissionPicture: View {
    let list: LocalizedStringResource
    let isOn: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(list)
                .font(Theme.small)
                .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
                .padding(.leading, 12)
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 6, style: .circular).fill(Theme.fieldFill).frame(width: 28, height: 28)
                    Capsule().fill(Theme.fieldFill).frame(width: 84, height: 8)
                    Spacer()
                    SwitchPicture(isOn: false)
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 14)
                Theme.separator.frame(height: 1)
                HStack(spacing: 10) {
                    AppIconView(size: 28)
                    Text(verbatim: "Shot").font(Theme.label).foregroundStyle(Theme.ink)
                    Spacer()
                    SwitchPicture(isOn: true)
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 14)
            }
            .depth(.group, fill: Theme.group, radius: Theme.Radius.group)
            if isOn {
                Label("Shot is on", systemImage: "checkmark")
                    .font(.scaled(12, weight: .semibold))
                    .foregroundStyle(ContrastAware(standard: Theme.secondaryText, increased: Theme.ink))
                    .padding(.leading, 12)
            }
        }
        .frame(width: 260)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct TryItPicture: View {
    let keys: [String]?
    let captured: Bool

    var body: some View {
        VStack(spacing: 26) {
            if let keys {
                BigKeycaps(keys: keys)
            }
            AreaPickPicture(captured: captured)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct AreaPickPicture: View {
    let captured: Bool

    private static let screen = CGSize(width: 248, height: 148)
    private static let area = CGRect(x: 58, y: 44, width: 132, height: 76)

    var body: some View {
        let screenShape = RoundedRectangle(cornerRadius: Theme.Radius.group, style: .circular)
        let area = Self.area
        ZStack(alignment: .topLeading) {
            desktop
            if captured {
                RoundedRectangle(cornerRadius: 3, style: .circular)
                    .fill(Theme.group)
                    .overlay {
                        Image(systemName: "checkmark")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(Theme.ink)
                    }
                    .inkBorder(RoundedRectangle(cornerRadius: 3, style: .circular), width: 1.5)
                    .frame(width: area.width, height: area.height)
                    .offset(x: area.minX, y: area.minY)
                    .transition(.opacity)
            } else {
                dim
                edge
                handles
                sizeChip
                Crosshair()
                    .offset(x: area.maxX - Crosshair.size / 2, y: area.maxY - Crosshair.size / 2)
            }
        }
        .frame(width: Self.screen.width, height: Self.screen.height, alignment: .topLeading)
        .clipShape(screenShape)
        .inkBorder(screenShape, width: 1.5)
        .animation(.easeOut(duration: 0.25), value: captured)
    }

    private static let wallpaper = Color(light: Color(hex: 0xE4E0D8), dark: Color(hex: 0x4A4A52))
    private static let windowFill = Color(light: .white, dark: Color(hex: 0x66666E))
    private static let textLine = Color(light: Color(hex: 0xE4E0D8), dark: Color(hex: 0x86868D))

    private var desktop: some View {
        ZStack(alignment: .topLeading) {
            Self.wallpaper
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 4) {
                    ForEach(0..<3, id: \.self) { _ in Circle().fill(Self.textLine).frame(width: 6, height: 6) }
                }
                .padding(.bottom, 4)
                ForEach([96, 150, 124, 140, 82], id: \.self) { width in
                    Capsule().fill(Self.textLine).frame(width: CGFloat(width), height: 7)
                }
            }
            .padding(12)
            .frame(width: 196, height: 120, alignment: .topLeading)
            .background(Self.windowFill, in: RoundedRectangle(cornerRadius: 6, style: .circular))
            .offset(x: 26, y: 16)
        }
    }

    private var dim: some View {
        Path { path in
            path.addRect(CGRect(origin: .zero, size: Self.screen))
            path.addRect(Self.area)
        }
        .fill(Color(red: 12 / 255, green: 12 / 255, blue: 16 / 255).opacity(0.42), style: FillStyle(eoFill: true))
    }

    private var edge: some View {
        let area = Self.area
        return ZStack(alignment: .topLeading) {
            Rectangle().strokeBorder(Color.black.opacity(0.35), lineWidth: 1)
                .frame(width: area.width + 4, height: area.height + 4)
                .offset(x: area.minX - 2, y: area.minY - 2)
            Rectangle().strokeBorder(Color.white.opacity(0.95), lineWidth: 1)
                .frame(width: area.width + 2, height: area.height + 2)
                .offset(x: area.minX - 1, y: area.minY - 1)
        }
    }

    private var handles: some View {
        let area = Self.area
        let points = [
            CGPoint(x: area.minX, y: area.minY), CGPoint(x: area.midX, y: area.minY), CGPoint(x: area.maxX, y: area.minY),
            CGPoint(x: area.minX, y: area.midY), CGPoint(x: area.maxX, y: area.midY),
            CGPoint(x: area.minX, y: area.maxY), CGPoint(x: area.midX, y: area.maxY),
        ]
        return ZStack(alignment: .topLeading) {
            ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                Circle()
                    .fill(Color.white)
                    .inkBorder(Circle(), width: 1.5, color: Color(hex: 0x16161A))
                    .frame(width: 8, height: 8)
                    .offset(x: point.x - 4, y: point.y - 4)
            }
        }
    }

    private var sizeChip: some View {
        Text(verbatim: "1280 × 720")
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundStyle(.white)
            .padding(.vertical, 2)
            .padding(.horizontal, 6)
            .background(Color(red: 26 / 255, green: 26 / 255, blue: 30 / 255).opacity(0.88), in: RoundedRectangle(cornerRadius: 6, style: .circular))
            .fixedSize()
            .offset(x: Self.area.minX, y: Self.area.minY - 24)
    }
}

private struct Crosshair: View {
    static let size: CGFloat = 18

    var body: some View {
        let path = Path { path in
            let mid = Self.size / 2
            let gap: CGFloat = 2
            path.move(to: CGPoint(x: 0, y: mid))
            path.addLine(to: CGPoint(x: mid - gap, y: mid))
            path.move(to: CGPoint(x: mid + gap, y: mid))
            path.addLine(to: CGPoint(x: Self.size, y: mid))
            path.move(to: CGPoint(x: mid, y: 0))
            path.addLine(to: CGPoint(x: mid, y: mid - gap))
            path.move(to: CGPoint(x: mid, y: mid + gap))
            path.addLine(to: CGPoint(x: mid, y: Self.size))
        }
        ZStack {
            path.stroke(Color.white, style: StrokeStyle(lineWidth: 3, lineCap: .round))
            path.stroke(Color(hex: 0x16161A), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
        }
        .frame(width: Self.size, height: Self.size)
    }
}
