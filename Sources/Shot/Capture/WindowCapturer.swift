import AppKit
import os
import ScreenCaptureKit
import ShotCore

private let log = Logger.shot("capture")

enum WindowCapturer {
    private static let roomForShadowPerSide: CGFloat = 150

    struct Result: @unchecked Sendable {
        let image: CGImage
        let scale: CGFloat
    }

    @MainActor
    static func onScreenWindows() -> [WindowInfo] {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        let listed = WindowInfo.parse(list, excludingPID: ProcessInfo.processInfo.processIdentifier, keeping: ShotWindows.capturable)
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        let clickable = WindowInfo.withoutClickThrough(listed, in: list) { point, windowAbove in
            let hit = NSWindow.windowNumber(at: Geometry.flip(point, primaryHeight: primaryHeight), belowWindowWithWindowNumber: Int(windowAbove))
            return hit > 0 ? UInt32(hit) : nil
        }
        for window in listed where !clickable.contains(window) {
            log.debug("Skipped click-through window \(window.windowID) of \(window.ownerName ?? "an unnamed app", privacy: .public)")
        }
        return clickable
    }

    static func capture(windowID: CGWindowID, includeShadow: Bool) async throws -> Result {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let window = content.windows.first(where: { $0.windowID == windowID }) else {
            throw CaptureError.windowNotFound
        }
        let filter = SCContentFilter(desktopIndependentWindow: window)
        let scale = CGFloat(filter.pointPixelScale)
        let roomForShadow: CGFloat = includeShadow ? roomForShadowPerSide : 0
        let config = SCStreamConfiguration()
        config.width = Int((filter.contentRect.width + roomForShadow * 2) * scale)
        config.height = Int((filter.contentRect.height + roomForShadow * 2) * scale)
        config.ignoreShadowsSingleWindow = !includeShadow
        config.showsCursor = false
        config.captureResolution = .best
        let captured: CGImage = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        let image = includeShadow ? ImageTrim.trimTransparentEdges(captured) : captured
        log.debug("Window \(windowID) frame \(window.frame.debugDescription, privacy: .public) contentRect \(filter.contentRect.debugDescription, privacy: .public) image \(image.width)x\(image.height)")
        return Result(image: image, scale: scale)
    }

    static func corners(windowID: CGWindowID) async throws -> CornerRadii {
        let window = try await capture(windowID: windowID, includeShadow: false)
        return CornerRadii.measured(in: window.image, scale: window.scale)
    }

    static func capturePage(of info: WindowInfo, insets: PageInsets) async throws -> Result {
        let window = try await capture(windowID: info.windowID, includeShadow: false)
        let page = insets.page(in: CGRect(origin: .zero, size: info.frame.size))
        let pixels = CGRect(x: page.minX * window.scale, y: page.minY * window.scale, width: page.width * window.scale, height: page.height * window.scale)
            .integral
            .intersection(CGRect(x: 0, y: 0, width: window.image.width, height: window.image.height))
        guard let cropped = window.image.cropping(to: pixels) else {
            throw CaptureError.encodingFailed
        }
        return Result(image: cropped, scale: window.scale)
    }
}
