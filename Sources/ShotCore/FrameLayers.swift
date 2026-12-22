import Foundation

enum AnnotationFrame {
    struct Item: Equatable {
        var annotation: Annotation
        var rotation: Double = 0
        var opacity: Double = 1
        var wipe: EdgeState.Wipe?

        var isPlain: Bool { abs(rotation) < 1e-6 && opacity >= 0.999 && wipe == nil }
    }

    static func needsPicture(_ annotation: Annotation) -> Bool {
        switch annotation.kind {
        case .highlight, .marker, .spotlight, .pixelate, .blur: true
        case .arrow, .line, .shape, .text, .counter, .note, .freehand, .image: false
        }
    }
}

enum FrameLayers {
    enum Source<Picture> {
        case picture(Picture, Clip)
        case annotation(AnnotationClip)
    }

    enum Layer<Picture> {
        case picture(Picture, Clip, EdgeState)
        case annotations([AnnotationFrame.Item])
    }

    static func layers<Picture>(
        of stack: [Source<Picture>], at time: Double, canvas: CGSize, hidden: Set<UUID>, drawn: [AnnotationClip], clipStyles: [UUID: ObjectStyle]
    ) -> [Layer<Picture>] {
        let replacements = Dictionary(drawn.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var stacked: Set<UUID> = []
        var layers: [Layer<Picture>] = []
        var run: [AnnotationFrame.Item] = []
        func item(_ clip: AnnotationClip) -> AnnotationFrame.Item {
            let state = clip.rendered(atTimeline: time, canvas: canvas)
            return AnnotationFrame.Item(annotation: state.annotation.withStoredPicture.showingFrame(after: time - clip.start + clip.playedBeforeStart), rotation: state.rotation, opacity: state.opacity, wipe: state.wipe)
        }
        func flush() {
            if !run.isEmpty {
                layers.append(.annotations(run))
                run = []
            }
        }
        for source in stack {
            switch source {
            case let .annotation(clip):
                guard hidden.contains(clip.id) else {
                    run.append(item(clip))
                    continue
                }
                if let replacement = replacements[clip.id], replacement.start <= time, time < replacement.end {
                    stacked.insert(clip.id)
                    run.append(item(replacement))
                }
            case let .picture(picture, clip):
                flush()
                var placed = clip
                placed.transform = clip.transform(atTimeline: time)
                if let style = clipStyles[clip.id] {
                    placed.style = style
                }
                let edge = clip.edgeState(atTimeline: time, canvas: canvas)
                placed.transform.opacity *= edge.opacity
                placed.transform.scale *= edge.scale
                placed.transform.offset.width += edge.offset.width
                placed.transform.offset.height += edge.offset.height
                layers.append(.picture(picture, placed, edge))
            }
        }
        run += drawn.filter { !stacked.contains($0.id) && $0.start <= time && time < $0.end }.map(item)
        flush()
        return layers
    }
}
