import CoreGraphics
import Foundation

public enum LayerMove: Sendable {
    case forward, backward, toFront, toBack
}

extension Array where Element: Identifiable {
    public func moving(_ ids: Set<Element.ID>, _ move: LayerMove) -> [Element] {
        var result = self
        var selected = result.map { ids.contains($0.id) }
        switch move {
        case .toFront:
            return filter { !ids.contains($0.id) } + filter { ids.contains($0.id) }
        case .toBack:
            return filter { ids.contains($0.id) } + filter { !ids.contains($0.id) }
        case .forward:
            for index in stride(from: result.count - 2, through: 0, by: -1) where selected[index] && !selected[index + 1] {
                result.swapAt(index, index + 1)
                selected.swapAt(index, index + 1)
            }
        case .backward:
            for index in stride(from: 1, to: result.count, by: 1) where selected[index] && !selected[index - 1] {
                result.swapAt(index, index - 1)
                selected.swapAt(index, index - 1)
            }
        }
        return result
    }

    public func moving(_ ids: Set<Element.ID>, toIndex index: Int) -> [Element] {
        var rest = filter { !ids.contains($0.id) }
        rest.insert(contentsOf: filter { ids.contains($0.id) }, at: Swift.min(Swift.max(index, 0), rest.count))
        return rest
    }
}

public enum LayerList {
    public static func backToFrontIndex(movingOffsets offsets: IndexSet, toOffset destination: Int, count: Int) -> Int {
        let frontIndex = destination - offsets.filter { $0 < destination }.count
        return count - offsets.count - frontIndex
    }

    public static func destination<ID: Hashable>(of ids: [ID], moving: Set<ID>, gap: Int) -> Int? {
        var rest = ids.filter { !moving.contains($0) }
        let staying = rest
        rest.insert(contentsOf: ids.filter { moving.contains($0) }, at: min(max(gap, 0), rest.count))
        guard rest != ids else {
            return nil
        }
        return gap < staying.count ? ids.firstIndex(of: staying[max(gap, 0)]) : ids.count
    }
}

extension Annotation {
    public var layerSymbol: String {
        switch kind {
        case .arrow: "arrow.up.right"
        case .line: "line.diagonal"
        case let .shape(shape, _): shape.symbol
        case .highlight, .marker: "highlighter"
        case .pixelate: "squareshape.split.3x3"
        case .blur: "drop.halffull"
        case .spotlight: "flashlight.on.fill"
        case .text: "textformat"
        case .counter: "1.circle"
        case .note where isCallout: "bubble.left"
        case .note: "note.text"
        case .freehand: "scribble"
        case .image where isSticker: "face.smiling"
        case .image: "photo"
        }
    }

    public func drawnArea() -> CGRect {
        if case .spotlight = kind {
            return .infinite
        }
        return paintedBounds
    }
}

public enum LaneDrop: Equatable, Sendable {
    case onto(Int)
    case insert(Int)
}

extension Project {
    public var overlayTracks: [Track] {
        tracks.filter { $0.kind == .overlay }
    }

    public var stackedTrackIndices: [Int] {
        tracks.indices.filter { $0 != 0 && tracks[$0].kind != .audio }
    }

    public func trackID(of id: UUID) -> UUID? {
        tracks.first { $0.annotations.contains { $0.id == id } || $0.clips.contains { $0.id == id } }?.id
    }

    public func moving(clip id: UUID, toStart start: Double, onto drop: LaneDrop, snapWithin threshold: Double? = nil, snapTo extra: [Double] = []) -> Project? {
        guard let source = tracks.firstIndex(where: { $0.annotations.contains { $0.id == id } || $0.clips.contains { $0.id == id } }),
              source != 0, tracks[source].kind != .audio else {
            return nil
        }
        let stayPut = { moving(clip: id, toStart: start, snapWithin: threshold, snapTo: extra) }
        let placed: Range<Double>
        var shift = 0.0
        if let annotation = annotationClip(id) {
            let start = snappedStart(of: annotation, at: start, within: threshold, to: extra)
            placed = start..<(start + annotation.duration)
        } else {
            guard let clip = clip(id), isFree(clip), let delta = moveDelta(of: clip, toStart: start, snapWithin: threshold, snapTo: extra, keepingIn: group(of: clip).filter { $0.id != id }) else {
                return nil
            }
            shift = delta
            placed = (clip.start + delta)..<(clip.end + delta)
        }
        let kind = tracks[source].kind
        let alone = tracks[source].clips.count + tracks[source].annotations.count == 1
        var result = self
        let target: Int
        switch drop {
        case let .onto(index):
            guard tracks.indices.contains(index), index != 0, tracks[index].kind != .audio else {
                return nil
            }
            if index == source || tracks[source].isCaptions {
                return stayPut()
            }
            let track = tracks[index]
            let free = track.clips.allSatisfy { $0.end <= placed.lowerBound + 1e-9 || $0.start >= placed.upperBound - 1e-9 }
                && track.annotations.allSatisfy { $0.end <= placed.lowerBound + 1e-9 || $0.start >= placed.upperBound - 1e-9 }
            if track.kind == kind, !track.isLocked, !track.isCaptions, free {
                target = index
            } else {
                target = index + 1
                result.tracks.insert(Track(kind: kind), at: target)
            }
        case let .insert(index):
            if tracks[source].isCaptions || (alone && (index == source || index == source + 1)) {
                return stayPut()
            }
            target = min(max(index, 1), tracks.count)
            result.tracks.insert(Track(kind: kind), at: target)
        }
        guard let from = result.tracks.firstIndex(where: { $0.id == tracks[source].id }) else {
            return nil
        }
        if var annotation = annotationClip(id) {
            annotation.start = placed.lowerBound
            result.tracks[from].annotations.removeAll { $0.id == id }
            result.tracks[target].annotations.append(annotation)
            result.tracks[target].annotations.sort { $0.start < $1.start }
        } else if let clip = clip(id) {
            result = result.changing(group(of: clip).map(\.id)) { $0.start += shift }
            result.tracks[from].clips.removeAll { $0.id == id }
            var moved = clip
            moved.start += shift
            result.tracks[target].clips.append(moved)
            result.tracks[target].clips.sort { $0.start < $1.start }
        }
        if result.tracks[from].isEmpty {
            result.tracks.remove(at: from)
        }
        return result
    }

    public func moving(clip id: UUID, _ move: LayerMove) -> Project? {
        guard let source = tracks.firstIndex(where: { $0.annotations.contains { $0.id == id } || $0.clips.contains { $0.id == id } }),
              let start = annotationClip(id)?.start ?? clip(id)?.start else {
            return nil
        }
        let stacked = stackedTrackIndices
        let above = stacked.filter { $0 > source }, below = stacked.filter { $0 < source }
        let moved: Project? = switch move {
        case .forward: moving(clip: id, toStart: start, onto: above.first.map(LaneDrop.onto) ?? .insert(source + 1))
        case .backward: movingDown(id, toStart: start, onto: below.last) ?? moving(clip: id, toStart: start, onto: .insert(source))
        case .toFront: moving(clip: id, toStart: start, onto: above.last.map(LaneDrop.onto) ?? .insert(source + 1))
        case .toBack: movingDown(id, toStart: start, onto: below.first) ?? moving(clip: id, toStart: start, onto: .insert(source))
        }
        guard let moved, moved != self else {
            return nil
        }
        return moved
    }

    private func movingDown(_ id: UUID, toStart start: Double, onto index: Int?) -> Project? {
        guard let index, let onto = moving(clip: id, toStart: start, onto: .onto(index)) else {
            return nil
        }
        return onto.trackID(of: id) == tracks[index].id ? onto : moving(clip: id, toStart: start, onto: .insert(index))
    }

    public func deletingOverlays(_ ids: Set<UUID>) -> Project {
        var result = self
        result.tracks.removeAll { $0.kind == .overlay && ids.contains($0.id) }
        return result
    }
}

public enum FrameRowDetail {
    static let named: [(name: String, width: CGFloat, height: CGFloat)] = [
        ("1:1", 1, 1), ("4:3", 4, 3), ("3:4", 3, 4), ("16:9", 16, 9), ("9:16", 9, 16),
    ]

    public static func label(for size: CGSize, locale: Locale = .current) -> String {
        guard size.width >= 1, size.height >= 1 else {
            return ""
        }
        for shape in named {
            let ratio = shape.width / shape.height
            if abs(size.width - size.height * ratio) <= 1 || abs(size.height - size.width / ratio) <= 1 {
                return shape.name
            }
        }
        return EditorToolbarLayout.sizeLabel(size, locale: locale)
    }
}
