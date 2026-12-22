import AppKit
import ScreenCaptureKit
import ShotCore

struct FrozenDisplay: @unchecked Sendable {
    let displayID: CGDirectDisplayID
    let frame: CGRect
    let scale: CGFloat
    let image: CGImage
}

extension NSScreen {
    var displayID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }

    var menuBarHeight: CGFloat {
        MenuBar.height(screenFrame: frame, visibleFrame: visibleFrame, safeAreaTop: safeAreaInsets.top)
    }

    var fullCaptureFrame: CGRect {
        Preferences().excludesMenuBar ? MenuBar.frameBelow(screenFrame: frame, height: menuBarHeight) : frame
    }

    var fullCaptureCorners: CornerRadii {
        .screen(notchHeight: safeAreaInsets.top, includesMenuBar: fullCaptureFrame == frame)
    }

    static var underPointer: NSScreen? {
        let location = NSEvent.mouseLocation
        return screens.first { NSMouseInRect(location, $0.frame, false) } ?? main
    }
}

enum CaptureError: LocalizedError {
    case displayNotFound
    case windowNotFound
    case encodingFailed

    var errorDescription: String? {
        switch self {
        case .displayNotFound: "Couldn't find that display. Try again."
        case .windowNotFound: "Couldn't capture that window: it's no longer on screen."
        case .encodingFailed: "Couldn't create the screenshot. Try again."
        }
    }
}

struct CaptureJob: @unchecked Sendable {
    let filter: SCContentFilter
    let config: SCStreamConfiguration
}

@MainActor
enum DisplayCapturer {
    private struct Target: Sendable {
        let displayID: CGDirectDisplayID
        let frame: CGRect
        let backingScale: CGFloat
    }

    static func captureAll(screens: [NSScreen] = NSScreen.screens) async throws -> [FrozenDisplay] {
        let prefs = Preferences()
        return try await capture(targets(screens), showsCursor: prefs.captureShowsCursor, keeping: ShotWindows.capturable)
    }

    static func captureForMagnifier() async throws -> [FrozenDisplay] {
        try await capture(targets(NSScreen.screens), showsCursor: false, keeping: ShotWindows.capturable)
    }

    static func captureForColorPicking() async throws -> [FrozenDisplay] {
        try await capture(targets(NSScreen.screens), showsCursor: false, keeping: ShotWindows.capturable, excludingShot: false)
    }

    private static func targets(_ screens: [NSScreen]) -> [Target] {
        screens.map { Target(displayID: $0.displayID, frame: $0.frame, backingScale: $0.backingScaleFactor) }
    }

    private nonisolated static func capture(_ targets: [Target], showsCursor: Bool, keeping keptIDs: Set<CGWindowID>, excludingShot: Bool = true) async throws -> [FrozenDisplay] {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        return try await withThrowingTaskGroup(of: FrozenDisplay.self) { group in
            for target in targets {
                guard let display = content.displays.first(where: { $0.displayID == target.displayID }) else {
                    throw CaptureError.displayNotFound
                }
                let ownApps = excludingShot ? content.applications.filter { $0.bundleIdentifier == Bundle.main.bundleIdentifier } : []
                let kept = content.windows.filter { keptIDs.contains($0.windowID) }
                let filter = SCContentFilter(display: display, excludingApplications: ownApps, exceptingWindows: kept)
                let config = SCStreamConfiguration()
                config.width = Int(target.frame.width * target.backingScale)
                config.height = Int(target.frame.height * target.backingScale)
                config.showsCursor = showsCursor
                config.captureResolution = .best
                let job = CaptureJob(filter: filter, config: config)
                group.addTask {
                    let image = try await SCScreenshotManager.captureImage(contentFilter: job.filter, configuration: job.config)
                    return FrozenDisplay(displayID: target.displayID, frame: target.frame, scale: CGFloat(image.width) / target.frame.width, image: image)
                }
            }
            var results: [FrozenDisplay] = []
            for try await frozen in group {
                results.append(frozen)
            }
            return results
        }
    }
}
