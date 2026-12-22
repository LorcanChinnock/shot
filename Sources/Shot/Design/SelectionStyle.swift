import AppKit
import SwiftUI

@MainActor
enum SelectionStyle {
    static let lineWidth: CGFloat = 1.5
    static let dash: [CGFloat] = [4, 3]
    static let handleSize: CGFloat = 8

    static var color: Color { Color(nsColor: .controlAccentColor) }

    static func outline(_ rect: CGRect) {
        let path = NSBezierPath(rect: rect)
        path.lineWidth = lineWidth
        path.setLineDash(dash, count: dash.count, phase: 0)
        NSColor.controlAccentColor.setStroke()
        path.stroke()
    }

    static func outline(through corners: [CGPoint]) {
        guard let first = corners.first else {
            return
        }
        let path = NSBezierPath()
        path.move(to: first)
        corners.dropFirst().forEach { path.line(to: $0) }
        path.close()
        path.lineWidth = lineWidth
        path.setLineDash(dash, count: dash.count, phase: 0)
        NSColor.controlAccentColor.setStroke()
        path.stroke()
    }

    static func stem(from base: CGPoint, to knob: CGPoint) {
        let path = NSBezierPath()
        path.move(to: base)
        path.line(to: knob)
        path.lineWidth = lineWidth
        NSColor.controlAccentColor.setStroke()
        path.stroke()
        handle(at: knob, round: true)
    }

    static func handle(at center: CGPoint, round: Bool = false) {
        let box = CGRect(x: center.x - handleSize / 2, y: center.y - handleSize / 2, width: handleSize, height: handleSize)
        let path = round ? NSBezierPath(ovalIn: box) : NSBezierPath(rect: box)
        NSColor.white.setFill()
        path.fill()
        path.lineWidth = lineWidth
        NSColor.controlAccentColor.setStroke()
        path.stroke()
    }
}

struct SelectionHandle: View {
    var round = false
    var hitSize: CGFloat = 20

    var body: some View {
        ZStack {
            if round {
                Circle().fill(.white).overlay(Circle().stroke(SelectionStyle.color, lineWidth: SelectionStyle.lineWidth))
            } else {
                Rectangle().fill(.white).overlay(Rectangle().stroke(SelectionStyle.color, lineWidth: SelectionStyle.lineWidth))
            }
        }
        .frame(width: SelectionStyle.handleSize, height: SelectionStyle.handleSize)
        .frame(width: hitSize, height: hitSize)
        .contentShape(Rectangle())
    }
}
