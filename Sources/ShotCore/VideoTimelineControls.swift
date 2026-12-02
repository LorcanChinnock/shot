import Foundation

public enum VideoWell {
    public static let sideInset: CGFloat = 64
    public static let verticalInset: CGFloat = 20

    public static let cropBarGap: CGFloat = 8

    public static func videoRect(showing frame: CGSize, in size: CGSize, bottomClearance: CGFloat = 0) -> CGRect {
        let bottom = bottomClearance > 0 ? max(verticalInset, bottomClearance + cropBarGap) : verticalInset
        let room = CGSize(width: max(0, size.width - sideInset * 2), height: max(0, size.height - verticalInset - bottom))
        guard frame.width > 0, frame.height > 0, room.width > 0, room.height > 0 else {
            return CGRect(x: size.width / 2, y: size.height / 2, width: 0, height: 0)
        }
        let scale = min(room.width / frame.width, room.height / frame.height)
        let width = frame.width * scale
        let height = frame.height * scale
        let x = (size.width - width) / 2
        let y = verticalInset + (room.height - height) / 2
        return CGRect(x: x, y: y, width: width, height: height)
    }
}

extension LaneLayout {
    public enum Name: Equatable, Sendable {
        case draw
        case text
        case video
        case sound
        case voiceover
        case captions
    }

    public static let labelWidth: CGFloat = 70
}

extension Project {
    public func laneName(ofTrack index: Int) -> LaneLayout.Name {
        let track = tracks[index]
        switch track.kind {
        case .video: return .video
        case .audio: return track.isVoiceover ? .voiceover : .sound
        case .overlay:
            if track.isCaptions { return .captions }
            let allText = !track.annotations.isEmpty && track.annotations.allSatisfy {
                if case .text = $0.annotation.kind { true } else { false }
            }
            return allText ? .text : .draw
        }
    }

    public struct CutMark: Equatable, Sendable {
        public var time: Double
        public var length: Double
    }

    public var mainCutMarks: [CutMark] {
        zip(main.clips, main.clips.dropFirst()).compactMap { previous, next in
            let length = next.sourceStart - previous.sourceEnd
            return next.source == previous.source && abs(length) > Self.shortestClip ? CutMark(time: next.start, length: length) : nil
        }
    }
}

extension TimelineZoom {
    public static func sliderPosition(for zoom: Double) -> Double {
        let clamped = min(max(zoom, range.lowerBound), range.upperBound)
        return log(clamped / range.lowerBound) / log(range.upperBound / range.lowerBound)
    }

    public static func label(for zoom: Double) -> String {
        let clamped = min(max(zoom, range.lowerBound), range.upperBound)
        guard clamped > range.lowerBound * 1.01 else {
            return String(localized: "Fit")
        }
        let digits = clamped < 10 ? 1 : 0
        let times = clamped.formatted(.number.precision(.fractionLength(0...digits)).rounded(rule: .toNearestOrAwayFromZero))
        return String(localized: "\(times)×")
    }

    public static func zoom(atSliderPosition position: Double) -> Double {
        let clamped = min(max(position, 0), 1)
        return range.lowerBound * pow(range.upperBound / range.lowerBound, clamped)
    }
}
