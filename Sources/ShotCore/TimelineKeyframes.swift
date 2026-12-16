import CoreGraphics
import Foundation

extension ClipAnimation {
    static let presetDuration = 0.5

    public func lift(at time: Double) -> Double {
        let ends = [Self.entranceEnd(position), Self.entranceEnd(scale)].compactMap(\.self)
        let rise = ends.map { end in time > 0 && time < end ? sin(.pi * time / end) : 0 }.max() ?? 0
        return 1 + rise
    }

    private static func entranceEnd<Value>(_ keyframes: [Keyframe<Value>]) -> Double? {
        guard keyframes.count >= 2, keyframes[0].time <= Keyframes.tolerance, keyframes[1].value != keyframes[0].value,
              keyframes[1].time <= presetDuration + Keyframes.tolerance else {
            return nil
        }
        return keyframes[1].time
    }
}

extension Project {
    public func setting(values wanted: PropertyValues, ofClip id: UUID, at time: Double) -> Project? {
        var values = wanted
        values.opacity = min(max(values.opacity, 0), 1)
        values.scale = max(values.scale, 0.01)
        values.volume = min(max(values.volume, 0), 2)
        values.reveal = min(max(values.reveal, 0), 1)
        if let clip = clip(id) {
            let current = clip.values(atTimeline: time)
            var changed = clip
            let relative = max(0, time - clip.start)
            for property in AnimatedProperty.allCases where Self.differs(property, current, values) {
                if changed.animation.hasKeyframes(property) {
                    changed.animation.set(property, at: relative, to: values)
                } else {
                    switch property {
                    case .position: changed.transform.offset = values.position
                    case .scale: changed.transform.scale = values.scale
                    case .rotation: changed.transform.rotation = values.rotation
                    case .opacity: changed.transform.opacity = values.opacity
                    case .volume: changed.volume = min(max(values.volume, 0), 2)
                    case .reveal: break
                    }
                }
            }
            return replacing(clip: changed)
        }
        guard let note = annotationClip(id) else {
            return nil
        }
        let current = note.values(atTimeline: time)
        var changed = note
        let relative = max(0, time - note.start)
        for property in AnimatedProperty.allCases where Self.differs(property, current, values) {
            if changed.animation.hasKeyframes(property) {
                changed.animation.set(property, at: relative, to: values)
            } else {
                switch property {
                case .position: changed.transform.offset = values.position
                case .scale: changed.transform.scale = values.scale
                case .rotation: changed.transform.rotation = values.rotation
                case .opacity: changed.transform.opacity = values.opacity
                case .reveal: changed.reveal = values.reveal
                case .volume: break
                }
            }
        }
        return replacing(annotationClip: changed)
    }

    public func values(ofClip id: UUID, at time: Double) -> PropertyValues? {
        clip(id)?.values(atTimeline: time) ?? annotationClip(id)?.values(atTimeline: time)
    }

    public func animation(ofClip id: UUID) -> ClipAnimation? {
        clip(id)?.animation ?? annotationClip(id)?.animation
    }

    public func clipStart(_ id: UUID) -> Double? {
        clip(id)?.start ?? annotationClip(id)?.start
    }

    public func togglingKeyframe(_ property: AnimatedProperty, ofClip id: UUID, at time: Double) -> Project? {
        guard let start = clipStart(id), let current = values(ofClip: id, at: time), let animation = animation(ofClip: id) else {
            return nil
        }
        return replacing(animation: animation.togglingKeyframe(property, at: max(0, time - start), current: current), ofClip: id)
    }

    public func removingKeyframes(ofClip id: UUID, at time: Double) -> Project? {
        animation(ofClip: id).flatMap { replacing(animation: $0.removingKeyframes(at: time), ofClip: id) }
    }

    public func isAtDefaults(clip id: UUID) -> Bool {
        guard let animation = animation(ofClip: id), let base = clip(id)?.propertyValues ?? annotationClip(id)?.propertyValues else {
            return false
        }
        let atRest = !(clip(id)?.animatesAtItsEnds ?? annotationClip(id)?.animatesAtItsEnds ?? false)
        return animation.isEmpty && atRest && base.isDefault
    }

    public func resetting(clip id: UUID) -> Project? {
        if var changed = clip(id) {
            changed.animation = ClipAnimation()
            changed.transform = .identity
            changed.volume = PropertyValues().volume
            changed.entrance = nil
            changed.exit = nil
            return replacing(clip: changed)
        }
        if var changed = annotationClip(id) {
            changed.animation = ClipAnimation()
            changed.transform = .identity
            changed.reveal = PropertyValues().reveal
            changed.entrance = nil
            changed.exit = nil
            return replacing(annotationClip: changed)
        }
        return nil
    }

    public func settingEasing(_ easing: Easing, ofClip id: UUID, at time: Double) -> Project? {
        animation(ofClip: id).flatMap { replacing(animation: $0.settingEasing(easing, at: time), ofClip: id) }
    }

    public func movingKeyframes(ofClip id: UUID, from time: Double, to new: Double) -> Project? {
        guard let animation = animation(ofClip: id) else {
            return nil
        }
        let length = clip(id)?.length ?? annotationClip(id)?.duration ?? 0
        return replacing(animation: animation.movingKeyframes(from: time, to: min(max(new, 0), length)), ofClip: id)
    }

    public func keyableProperties(ofClip id: UUID) -> [AnimatedProperty] {
        if let clip = clip(id) {
            let isSound = tracks.contains { $0.kind == .audio && $0.clips.contains { $0.id == clip.id } }
            return isSound ? [.volume] : [.position, .scale, .rotation, .opacity]
        }
        guard let note = annotationClip(id) else {
            return []
        }
        return [.position, .scale, .rotation, .opacity] + (note.annotation.canReveal ? [.reveal] : [])
    }

    private static func differs(_ property: AnimatedProperty, _ a: PropertyValues, _ b: PropertyValues) -> Bool {
        a[property].differs(from: b[property])
    }

    func replacing(clip changed: Clip) -> Project {
        var result = self
        for track in result.tracks.indices {
            for index in result.tracks[track].clips.indices where result.tracks[track].clips[index].id == changed.id {
                result.tracks[track].clips[index] = changed
            }
        }
        return result
    }

    func replacing(annotationClip changed: AnnotationClip) -> Project {
        var result = self
        for track in result.tracks.indices {
            for index in result.tracks[track].annotations.indices where result.tracks[track].annotations[index].id == changed.id {
                result.tracks[track].annotations[index] = changed
            }
        }
        return result
    }

    private func replacing(animation: ClipAnimation, ofClip id: UUID) -> Project? {
        if var changed = clip(id) {
            changed.animation = animation
            return replacing(clip: changed)
        }
        if var changed = annotationClip(id) {
            changed.animation = animation
            return replacing(annotationClip: changed)
        }
        return nil
    }
}
