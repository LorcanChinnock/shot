import AppKit
import ImageIO
import os
import ShotCore

@MainActor
enum DesktopPicture {
    static func current() async -> CGImage? {
        guard let screen = NSScreen.main ?? NSScreen.screens.first, let url = NSWorkspace.shared.desktopImageURL(for: screen) else {
            return nil
        }
        let loaded = await Task.detached { () -> SendableImage? in
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
                return nil
            }
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 2400,
            ]
            return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary).map(SendableImage.init)
        }.value
        guard let loaded else {
            Logger.shot("style").notice("Couldn't read the desktop picture, so Desktop draws its own grey")
            return nil
        }
        return loaded.image
    }
}
