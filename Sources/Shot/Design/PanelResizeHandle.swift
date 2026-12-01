import AppKit
import SwiftUI

struct PanelResizeHandle: View {
    @Binding var width: Double
    let range: ClosedRange<Double>
    let defaultWidth: Double
    var onCollapse: (() -> Void)?
    @State private var startWidth: Double?
    @State private var hovering = false

    private static let collapseDistance: Double = 50

    var body: some View {
        Color.clear
            .frame(width: 14)
            .overlay {
                Capsule()
                    .fill(Theme.ink.opacity(hovering || startWidth != nil ? 0.4 : 0))
                    .frame(width: 4, height: 40)
            }
            .contentShape(Rectangle())
            .pointerStyle(.columnResize)
            .onHover { hovering = $0 }
            .gesture(
                DragGesture(minimumDistance: 1, coordinateSpace: .global)
                    .onChanged { drag in
                        let start = startWidth ?? width
                        startWidth = start
                        width = min(max(start + drag.translation.width, range.lowerBound), range.upperBound)
                    }
                    .onEnded { drag in
                        let proposed = (startWidth ?? width) + drag.translation.width
                        startWidth = nil
                        if proposed < range.lowerBound - Self.collapseDistance {
                            onCollapse?()
                            width = defaultWidth
                        }
                    }
            )
            .onTapGesture {
                if NSApp.currentEvent?.clickCount == 2 {
                    width = defaultWidth
                }
            }
            .accessibilityElement()
            .accessibilityLabel(Text("Resize panel"))
            .accessibilityValue(Text("\(Int(width)) points wide"))
            .accessibilityAdjustableAction { direction in
                let step = 20.0
                switch direction {
                case .increment: width = min(width + step, range.upperBound)
                case .decrement: width = max(width - step, range.lowerBound)
                @unknown default: break
                }
            }
            .help(Text("Drag to resize. Double-click to reset."))
    }
}
