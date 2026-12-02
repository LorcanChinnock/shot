import Foundation

public enum VideoExportPanel {
    public enum Group: Equatable, Sendable {
        case format, frameRate, width, mute, speed, captionFile
    }

    public static func groups(for format: VideoExportFormat, hasCaptions: Bool = false) -> [Group] {
        switch format {
        case .gif: [.format, .frameRate, .width, .speed]
        case .mp4: [.format, .mute, .speed] + (hasCaptions ? [.captionFile] : [])
        }
    }

    public static func speedIsLocked(format: VideoExportFormat, isComposite: Bool) -> Bool {
        isComposite && format == .mp4
    }

    public struct Length: Equatable, Sendable {
        public var seconds: Double
        public var truncated: Bool
    }

    public static func length(of keptLength: Double, options: VideoExportOptions, isComposite: Bool) -> Length {
        let speed = speedIsLocked(format: options.format, isComposite: isComposite) ? 1 : options.speed
        let played = keptLength / max(speed, 0.01)
        guard options.format == .gif, played > GIFExporter.maxDuration else {
            return Length(seconds: played, truncated: false)
        }
        return Length(seconds: GIFExporter.maxDuration, truncated: true)
    }

    public static func widthLabel(_ width: Int) -> String {
        width == VideoExportOptions.originalWidth ? String(localized: "Full", comment: "Export panel, GIF width: keep the video's own width.") : "\(width)"
    }

    public static func speedLabel(_ speed: Double) -> String {
        (speed.rounded() == speed ? "\(Int(speed))" : "\(speed)") + "×"
    }
}
