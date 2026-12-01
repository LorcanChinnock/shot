import Foundation
import UniformTypeIdentifiers

public enum ShotURL: Equatable, Sendable {
    case action(ShotAction, target: CaptureTarget? = nil)
    case pause
    case gallery
    case settings(section: String?)
    case welcome
    case captureTimer(seconds: Int)
    case edit(EditorRoute)

    public static let schemes: Set<String> = ["shot", "shot-dev"]

    private static let captureAliases: [String: (ShotAction, CaptureTarget)] = [
        "capture-area": (.screenshot, .area),
        "capture-window": (.screenshot, .window),
        "capture-fullscreen": (.screenshot, .screen),
        "record-window": (.record, .window),
        "record-fullscreen": (.record, .screen),
    ]

    private static let queryAliases: [String: (name: String, value: String, target: CaptureTarget)] = [
        "record": ("full", "1", .screen),
    ]

    public enum ParseError: LocalizedError, Equatable {
        case notShot
        case missingPath(host: String)
        case unknownHost(String)
        case invalidSeconds(String)

        public var errorDescription: String? {
            switch self {
            case .notShot: "Not a shot:// URL"
            case let .missingPath(host): "Missing path for \(host)"
            case let .unknownHost(host): "Unknown action: \(host)"
            case let .invalidSeconds(value): "Seconds must be a whole number from \(ScreenshotTimer.urlDelays.lowerBound) to \(ScreenshotTimer.urlDelays.upperBound), not \(value)"
            }
        }
    }

    public init(_ url: URL) throws(ParseError) {
        guard let scheme = url.scheme, Self.schemes.contains(scheme), let host = url.host() else {
            throw .notShot
        }
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? {
            query.first { $0.name == name }?.value
        }
        switch host {
        case "pause":
            self = .pause
        case "gallery":
            self = .gallery
        case "settings":
            let section = value("section")
            self = section == "gallery" ? .gallery : .settings(section: section)
        case "welcome":
            self = .welcome
        case "capture-timer":
            guard let text = value("seconds") else {
                self = .captureTimer(seconds: ScreenshotTimer.defaultDelay)
                break
            }
            guard let seconds = Int(text), ScreenshotTimer.urlDelays.contains(seconds) else {
                throw .invalidSeconds(text)
            }
            self = .captureTimer(seconds: seconds)
        case _ where EditorRoute.hosts.contains(host):
            guard let route = EditorRoute(host: host, path: value("path")) else {
                throw .missingPath(host: host)
            }
            self = .edit(route)
        default:
            if let (action, target) = Self.captureAliases[host] {
                self = .action(action, target: target)
            } else if let action = ShotAction(rawValue: host) {
                self = .action(action, target: Self.queryAliases[host].flatMap { value($0.name) == $0.value ? $0.target : nil })
            } else {
                throw .unknownHost(host)
            }
        }
    }
}

public enum EditorRoute: Equatable, Sendable {
    case image(URL)
    case video(URL)

    public static let hosts: Set<String> = ["annotate", "edit-video"]

    public init?(host: String, path: String?) {
        guard Self.hosts.contains(host), let path, !path.isEmpty else {
            return nil
        }
        let url = URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
        self = host == "edit-video" ? .video(url) : EditorRoute(fileURL: url)
    }

    public init(fileURL: URL) {
        let isVideo = UTType(filenameExtension: fileURL.pathExtension)?.conforms(to: .movie) == true
        self = isVideo ? .video(fileURL) : .image(fileURL)
    }
}
