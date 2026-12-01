import Foundation

struct ScrollOvershoot {
    private struct Run {
        var reach: Int
        var lastPush: Int
        var returning = false
        var stillFrames = 0
        var lastView: Int
    }

    private var pending: [Run?] = Array(repeating: nil, count: 4)
    private var trims: [[(base: Int, reach: Int)]] = Array(repeating: [], count: 4)

    private static let settling = 36
    private static let stillNeeded = 3
    private static let drift = 1.5
    private static let share = 4

    typealias Extremes = (minX: Int, maxX: Int, minY: Int, maxY: Int)

    private static func reach(_ extremes: Extremes, edge: Int, width: Int, height: Int) -> Int {
        switch edge {
        case 0: -extremes.minY
        case 1: extremes.maxY + height
        case 2: -extremes.minX
        default: extremes.maxX + width
        }
    }

    private static func view(_ position: (x: Int, y: Int), edge: Int, width: Int, height: Int) -> Int {
        switch edge {
        case 0: -position.y
        case 1: position.y + height
        case 2: -position.x
        default: position.x + width
        }
    }

    static func region(_ edge: Int, base: Int, reach: Int) -> ScrollCanvas.Bounds {
        let huge = 1 << 30
        switch edge {
        case 0: return ScrollCanvas.Bounds(x0: -huge, y0: -reach, x1: huge, y1: -base)
        case 1: return ScrollCanvas.Bounds(x0: -huge, y0: base, x1: huge, y1: reach)
        case 2: return ScrollCanvas.Bounds(x0: -reach, y0: -huge, x1: -base, y1: huge)
        default: return ScrollCanvas.Bounds(x0: base, y0: -huge, x1: reach, y1: huge)
        }
    }

    @discardableResult
    mutating func update(frame: Int, before: Extremes, after: Extremes, position: (x: Int, y: Int), width: Int, height: Int, scale: Int) -> Bool {
        var settled = false
        let drift = Int((Self.drift * Double(scale)).rounded(.down))
        for edge in 0..<4 {
            let was = Self.reach(before, edge: edge, width: width, height: height)
            let now = Self.reach(after, edge: edge, width: width, height: height)
            let view = Self.view(position, edge: edge, width: width, height: height)
            if now > was {
                pending[edge] = Run(reach: now, lastPush: frame, lastView: view)
                continue
            }
            guard var run = pending[edge] else {
                continue
            }
            if frame - run.lastPush > Self.settling {
                pending[edge] = nil
                continue
            }
            run.stillFrames = abs(view - run.lastView) <= drift ? run.stillFrames + 1 : 0
            run.lastView = view
            if view < run.reach - drift {
                run.returning = true
            }
            if run.returning, run.stillFrames >= Self.stillNeeded {
                let limit = (edge < 2 ? height : width) / Self.share
                if run.reach - view > 0, run.reach - view <= limit {
                    trims[edge].append((view, run.reach))
                    settled = true
                }
                pending[edge] = nil
            } else {
                pending[edge] = run
            }
        }
        return settled
    }

    mutating func finish(width: Int, height: Int) {
        for edge in 0..<4 {
            guard let run = pending[edge], run.returning else {
                continue
            }
            let limit = (edge < 2 ? height : width) / Self.share
            if run.reach - run.lastView > 0, run.reach - run.lastView <= limit {
                trims[edge].append((run.lastView, run.reach))
            }
            pending[edge] = nil
        }
    }

    func kept(of seen: ScrollCanvas.Bounds, isBlank: (_ edge: Int, _ base: Int, _ reach: Int) -> Bool) -> ScrollCanvas.Bounds {
        var kept = seen
        func settle(_ edge: Int, _ start: Int) -> Int {
            var current = start
            while let trim = trims[edge].first(where: { $0.reach == current && isBlank(edge, $0.base, $0.reach) }) {
                current = trim.base
            }
            return current
        }
        kept.y0 = -settle(0, -seen.y0)
        kept.y1 = settle(1, seen.y1)
        kept.x0 = -settle(2, -seen.x0)
        kept.x1 = settle(3, seen.x1)
        return kept
    }
}
