import CoreGraphics
import Foundation

public struct CaptionWord: Equatable, Sendable {
    public var text: String
    public var leading: String
    public var start: Double
    public var end: Double

    public init(text: String, leading: String = " ", start: Double, end: Double) {
        self.text = text
        self.leading = leading
        self.start = start
        self.end = end
    }

    var midpoint: Double { (start + end) / 2 }
}

public struct CaptionTranscript: Equatable, Sendable {
    public private(set) var words: [CaptionWord] = []
    private var latest: [CaptionWord] = []

    public init() {}

    public mutating func hear(_ heard: [CaptionWord], endsUtterance: Bool) {
        if let ended = latest.last?.end, ended > 0, let restart = heard.first?.start, restart >= ended {
            keep(latest)
        }
        latest = heard
        if endsUtterance {
            finish()
        }
    }

    public mutating func finish() {
        keep(latest)
        latest = []
    }

    private mutating func keep(_ heard: [CaptionWord]) {
        guard let first = heard.first, let last = heard.last else {
            return
        }
        if let kept = words.last, last.end < kept.end {
            return
        }
        words.removeAll { $0.start >= first.start }
        words += heard
    }
}

public struct CaptionLine: Equatable, Sendable {
    public var text: String
    public var start: Double
    public var end: Double

    public init(text: String, start: Double, end: Double) {
        self.text = text
        self.start = start
        self.end = end
    }
}

public struct CaptionRules: Equatable, Sendable {
    public var maxWidth: Int
    public var maxDuration: Double
    public var pause: Double
    public var sentenceBreakWidth: Int
    public var linger: Double
    public var shortestShown: Double

    public init(maxWidth: Int = 56, maxDuration: Double = 6, pause: Double = 0.7, sentenceBreakWidth: Int = 24, linger: Double = 0.3, shortestShown: Double = 1) {
        self.maxWidth = maxWidth
        self.maxDuration = maxDuration
        self.pause = pause
        self.sentenceBreakWidth = sentenceBreakWidth
        self.linger = linger
        self.shortestShown = shortestShown
    }

    public static let standard = CaptionRules()
}

public enum CaptionPhase: Equatable, Sendable {
    case idle
    case working(Double)

    public var isWorking: Bool { self != .idle }

    public var fraction: Double? {
        if case let .working(fraction) = self { fraction } else { nil }
    }
}

public enum Captions {
    public static let fontSizePerHeight: CGFloat = 0.045
    public static let widthPerOutputWidth: CGFloat = 0.8
    public static let bottomMarginPerHeight: CGFloat = 0.06
    public static let box = RGBA(0, 0, 0, 0.72)
    public static let ink = RGBA(1, 1, 1)

    public static func lines(from words: [CaptionWord], rules: CaptionRules = .standard) -> [CaptionLine] {
        var groups: [[CaptionWord]] = []
        var current: [CaptionWord] = []
        for word in words.sorted(by: { $0.start < $1.start }) where !word.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if let first = current.first, let last = current.last {
                let joined = displayWidth(of: text(of: current + [word]))
                let endsSentence = endsSentence(last.text) && displayWidth(of: text(of: current)) >= rules.sentenceBreakWidth
                if word.start - last.end >= rules.pause || joined > rules.maxWidth || word.end - first.start > rules.maxDuration || endsSentence {
                    groups.append(current)
                    current = []
                }
            }
            current.append(word)
        }
        if !current.isEmpty {
            groups.append(current)
        }
        var lines = groups.map { CaptionLine(text: text(of: $0), start: $0[0].start, end: max($0[0].start, $0[$0.count - 1].end)) }
        for index in lines.indices {
            let limit = index + 1 < lines.count ? lines[index + 1].start : .infinity
            let lingered = max(lines[index].end + rules.linger, lines[index].start + rules.shortestShown)
            lines[index].end = min(lingered, limit)
        }
        return lines.filter { $0.end - $0.start >= TrimRange.minimumLength }
    }

    static func text(of words: [CaptionWord]) -> String {
        words.enumerated().reduce(into: "") { result, item in
            result += (item.offset == 0 ? "" : item.element.leading) + item.element.text
        }
        .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func endsSentence(_ text: String) -> Bool {
        guard let last = text.trimmingCharacters(in: .whitespacesAndNewlines).last else {
            return false
        }
        return ".?!。？！…".contains(last)
    }

    static func displayWidth(of text: String) -> Int {
        text.reduce(0) { total, character in
            total + ((character.unicodeScalars.first?.value ?? 0) >= 0x2E80 ? 2 : 1)
        }
    }

    public static func annotation(for text: String, in output: CGRect) -> Annotation {
        let size = (output.height * fontSizePerHeight).rounded()
        var annotation = Annotation(kind: .text(text, origin: .zero, fontSize: size), color: ink, fill: box, lineWidth: size / Annotation.textSizePerLineWidth)
        annotation.alignment = .center
        return placed(annotation, centeredAt: output.midX, bottom: output.maxY - output.height * bottomMarginPerHeight, in: output)
    }

    public static func keepingPlace(_ edited: Annotation, from previous: Annotation, in output: CGRect) -> Annotation {
        guard case let .text(string, _, _) = edited.kind, previous.text != string else {
            return edited
        }
        let before = previous.textBox ?? previous.bounds
        return placed(edited, centeredAt: before.midX, bottom: before.maxY, in: output)
    }

    private static func placed(_ annotation: Annotation, centeredAt midX: CGFloat, bottom: CGFloat, in output: CGRect) -> Annotation {
        guard case let .text(string, _, fontSize) = annotation.kind else {
            return annotation
        }
        var result = annotation
        let padding = (horizontal: fontSize * 0.4, vertical: fontSize * 0.2)
        let room = output.width * widthPerOutputWidth
        result.textWidth = nil
        let natural = result.bounds.width
        if natural + padding.horizontal * 2 > room {
            result.textWidth = max(TextLayout.minWidth(fontSize: fontSize), room - padding.horizontal * 2)
        }
        let size = result.bounds.size
        result.kind = .text(string, origin: CGPoint(x: midX - size.width / 2, y: bottom - padding.vertical - size.height), fontSize: fontSize)
        return result
    }

    public static func srt(from clips: [AnnotationClip]) -> String? {
        let cues = clips.sorted { $0.start < $1.start }.compactMap { clip -> (start: Int, end: Int, text: String)? in
            guard let text = clip.annotation.text else {
                return nil
            }
            let lines = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            guard !lines.isEmpty else {
                return nil
            }
            let start = milliseconds(clip.start)
            return (start, max(start, milliseconds(clip.end)), lines.joined(separator: "\n"))
        }
        guard !cues.isEmpty else {
            return nil
        }
        return cues.enumerated().map { index, cue in
            "\(index + 1)\n\(timestamp(cue.start)) --> \(timestamp(cue.end))\n\(cue.text)\n"
        }
        .joined(separator: "\n")
    }

    static func milliseconds(_ seconds: Double) -> Int {
        Int((max(0, seconds) * 1000).rounded())
    }

    static func timestamp(_ milliseconds: Int) -> String {
        let hours = milliseconds / 3_600_000, minutes = milliseconds / 60_000 % 60, seconds = milliseconds / 1000 % 60
        return String(format: "%02d:%02d:%02d,%03d", hours, minutes, seconds, milliseconds % 1000)
    }
}

extension Project {
    public var captionsTrackIndex: Int? {
        tracks.firstIndex { $0.kind == .overlay && $0.isCaptions }
    }

    public var captionClips: [AnnotationClip] {
        captionsTrackIndex.map { tracks[$0].annotations } ?? []
    }

    public var captionSources: [URL] {
        var seen = Set<URL>()
        return soundClips.map(\.clip.source).filter { seen.insert($0).inserted }
    }

    private var soundClips: [(clip: Clip, isVoiceover: Bool)] {
        tracks.filter { $0.kind == .audio && !$0.isMuted }.flatMap { track in
            track.clips.filter { $0.volume > 0 }.map { ($0, track.isVoiceover) }
        }
    }

    public func captionWords(from recognised: [URL: [CaptionWord]]) -> [CaptionWord] {
        let sounds = soundClips
        let voiced = sounds.filter(\.isVoiceover).map { $0.clip.start..<$0.clip.end }
        var mapped: [CaptionWord] = []
        for (clip, isVoiceover) in sounds {
            for word in recognised[clip.source] ?? [] where clip.sourceStart <= word.midpoint && word.midpoint < clip.sourceEnd {
                var placed = word
                placed.start = max(clip.start, clip.timeline(ofSource: word.start))
                placed.end = min(clip.end, clip.timeline(ofSource: word.end))
                if !isVoiceover, voiced.contains(where: { $0.contains(placed.start + (placed.end - placed.start) / 2) }) {
                    continue
                }
                mapped.append(placed)
            }
        }
        return mapped.sorted { $0.start < $1.start }
    }

    public func settingCaptions(_ lines: [CaptionLine]) -> Project? {
        let total = duration
        let output = outputRect
        let clips = lines.compactMap { line -> AnnotationClip? in
            let end = min(line.end, total)
            guard end - line.start >= TrimRange.minimumLength else {
                return nil
            }
            return AnnotationClip(annotation: Captions.annotation(for: line.text, in: output), start: line.start, duration: end - line.start)
        }
        guard !clips.isEmpty else {
            return nil
        }
        var result = self
        if let index = captionsTrackIndex {
            result.tracks[index].annotations = clips
        } else {
            var track = Track(kind: .overlay, annotations: clips)
            track.isCaptions = true
            result.tracks.append(track)
        }
        return result
    }

    public var removingCaptions: Project {
        var result = self
        result.tracks.removeAll { $0.kind == .overlay && $0.isCaptions }
        return result
    }

    public var captionFile: String? {
        Captions.srt(from: captionClips)
    }
}
