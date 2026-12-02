import ShotCore
import SwiftUI

struct VoiceoverCue: View {
    let phase: VoiceoverPhase

    var body: some View {
        switch phase {
        case .idle:
            EmptyView()
        case .countingDown(let remaining):
            Text(verbatim: "\(remaining)")
                .font(.scaled(56, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .frame(width: 104, height: 104)
                .background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: Theme.Radius.panel, style: .circular))
                .contentTransition(.numericText(countsDown: true))
                .animation(Motion.reduced ? nil : .snappy, value: remaining)
                .allowsHitTesting(false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Voiceover starts in \(remaining)"))
        case .recording:
            HStack(spacing: 6) {
                Circle()
                    .fill(Theme.record)
                    .frame(width: 8, height: 8)
                Text("Recording voiceover")
                    .font(.scaled(12, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(.black.opacity(0.6), in: Capsule())
            .padding(.top, 10)
            .frame(maxHeight: .infinity, alignment: .top)
            .allowsHitTesting(false)
            .accessibilityElement(children: .combine)
        }
    }
}
