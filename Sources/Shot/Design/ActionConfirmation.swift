import AppKit
import ShotCore
import SwiftUI

struct ActionConfirmation: Equatable, Identifiable {
    static let duration: Duration = .seconds(1.4)

    let id = UUID()
    let message: String

    init(_ message: LocalizedStringResource) {
        self.message = String(localized: message)
    }

    @MainActor
    func announce() {
        NSAccessibility.post(
            element: NSApp as Any, notification: .announcementRequested,
            userInfo: [.announcement: message, .priority: NSAccessibilityPriorityLevel.high.rawValue]
        )
    }
}

@MainActor
@Observable
final class ActionConfirmations<Target: Hashable> {
    private(set) var target: Target?
    private(set) var current: ActionConfirmation?
    @ObservationIgnored private var clearTask: Task<Void, Never>?

    func show(_ message: LocalizedStringResource, on target: Target) {
        let confirmation = ActionConfirmation(message)
        self.target = target
        current = confirmation
        confirmation.announce()
        clearTask?.cancel()
        clearTask = Task { [weak self] in
            try? await Task.sleep(for: ActionConfirmation.duration)
            guard !Task.isCancelled, let self, self.current?.id == confirmation.id else {
                return
            }
            self.target = nil
            self.current = nil
        }
    }

    func on(_ target: Target) -> ActionConfirmation? {
        self.target == target ? current : nil
    }
}

extension View {
    func confirmationFeedback(_ confirmation: ActionConfirmation?) -> some View {
        modifier(ConfirmationFeedback(confirmation: confirmation))
    }
}

private struct ConfirmationFeedback: ViewModifier {
    let confirmation: ActionConfirmation?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let bounce: CGFloat = confirmation != nil && !reduceMotion ? 1 : 0
        content
            .keyframeAnimator(initialValue: CGFloat(1), trigger: confirmation?.id) { view, scale in
                view.scaleEffect(scale)
            } keyframes: { _ in
                CubicKeyframe(1 - 0.08 * bounce, duration: 0.06)
                SpringKeyframe(1 + 0.07 * bounce, duration: 0.1)
                SpringKeyframe(1, duration: 0.08)
            }
            .overlay(alignment: .bottom) {
                ZStack {
                    if let confirmation {
                        ConfirmationBubble(message: confirmation.message)
                            .id(confirmation.id)
                            .transition(reduceMotion ? .opacity : .scale(scale: 0.6, anchor: .top).combined(with: .opacity))
                    }
                }
                .alignmentGuide(.bottom) { $0[.top] - 6 }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .animation(reduceMotion ? Motion.fade : .spring(duration: Moment.panelArrive.duration, bounce: 0.35), value: confirmation?.id)
    }
}

private struct ConfirmationBubble: View {
    let message: String

    var body: some View {
        Text(message)
            .font(.scaled(12, weight: .semibold))
            .foregroundStyle(.white)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .floatingPanel(Capsule(), opacity: FloatingPanel.Opacity.toast)
            .fixedSize()
    }
}

struct ConfirmableLabel<Label: View>: View {
    let confirmation: ActionConfirmation?
    @ViewBuilder let label: Label
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        label
            .opacity(confirmation == nil ? 1 : 0)
            .overlay {
                if let confirmation {
                    DrawnTick(draws: true)
                        .frame(width: 12, height: 12)
                        .id(confirmation.id)
                        .transition(reduceMotion ? .opacity : .scale(scale: 0.4).combined(with: .opacity))
                }
            }
    }
}

struct DrawnTick: View {
    let draws: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            TickShape()
                .trim(from: 0, to: progress)
                .stroke(style: StrokeStyle(lineWidth: TickShape.lineWidth * proxy.size.width / TickShape.units, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
        .onAppear {
            guard draws, let animation = Motion.animation(.tick, reduceMotion: reduceMotion) else {
                progress = 1
                return
            }
            withAnimation(animation) { progress = 1 }
        }
    }
}

struct TickMark: View {
    static let size: CGFloat = 20
    static let tickBox: CGFloat = 11

    let draws: Bool

    var body: some View {
        Circle()
            .fill(Theme.accent)
            .frame(width: Self.size, height: Self.size)
            .overlay {
                DrawnTick(draws: draws)
                    .foregroundStyle(Color(hex: 0x16161A))
                    .frame(width: Self.tickBox, height: Self.tickBox)
            }
            .accessibilityHidden(true)
    }
}

private struct TickShape: Shape {
    static let units: CGFloat = 24
    static let lineWidth: CGFloat = 3.4

    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * x / Self.units, y: rect.minY + rect.height * y / Self.units)
        }
        var path = Path()
        path.move(to: point(5, 12))
        path.addLine(to: point(10, 17))
        path.addLine(to: point(19, 7))
        return path
    }
}
