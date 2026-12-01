import AppKit
import os
import ShotCore

private let log = Logger.shot("color-sampler")

@MainActor
enum ColorSampler {
    private static var systemLoupe: NSColorSampler?
    private static var shotLoupeShowing = false

    static func sample(for purpose: ColorPickerOverlay.Purpose) async -> RGBA? {
        guard systemLoupe == nil, !shotLoupeShowing else {
            return nil
        }
        if Permissions.hasScreenCapture {
            shotLoupeShowing = true
            defer { shotLoupeShowing = false }
            do {
                let frozen = try await DisplayCapturer.captureForColorPicking()
                let displays = frozen.map { OverlayDisplay(frame: $0.frame, scale: $0.scale, image: $0.image) }
                return await ColorPickerOverlay.pick(displays: displays, purpose: purpose)
            } catch {
                log.error("Couldn't freeze the screen for Pick Colour, so the system loupe shows: \(error.localizedDescription)")
            }
        }
        return await systemSample()
    }

    private static func systemSample() async -> RGBA? {
        let sampler = NSColorSampler()
        systemLoupe = sampler
        defer { systemLoupe = nil }
        return await withCheckedContinuation { continuation in
            sampler.show { color in
                continuation.resume(returning: color.map { RGBA($0) })
            }
        }
    }

    static var isSystemLoupeShowing: Bool { systemLoupe != nil }

    nonisolated static func killUncancellableSystemLoupe() {
        let pkill = Process()
        pkill.executableURL = URL(fileURLWithPath: "/usr/bin/pkill")
        pkill.arguments = ["-9", "-x", "ColorSampler"]
        do {
            try pkill.run()
            pkill.waitUntilExit()
            if pkill.terminationStatus == 0 {
                log.notice("Ended a loupe left showing")
            }
        } catch {
            log.error("Couldn't end a loupe left showing: \(error.localizedDescription)")
        }
    }
}
