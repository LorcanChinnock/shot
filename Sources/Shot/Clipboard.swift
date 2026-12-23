import AppKit
import AudioToolbox
import ShotCore
import UniformTypeIdentifiers

struct SendableImage: @unchecked Sendable {
    let image: CGImage

    init(_ image: CGImage) {
        self.image = image
    }
}

@MainActor
enum Clipboard {
    static var canPaste: Bool {
        NSPasteboard.general.types?.contains(NSPasteboard.PasteboardType(AnnotationClipboard.pasteboardType)) == true || hasImages(on: .general)
    }

    static func copy(png: Data) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        let item = NSPasteboardItem()
        item.setData(png, forType: .png)
        pasteboard.writeObjects([item])
    }

    static func copy(imageAt url: URL) -> Bool {
        guard let image = ImageCodec.image(at: url) else {
            return false
        }
        let png = ImageFormat(fileExtension: url.pathExtension) == .png ? try? Data(contentsOf: url) : nil
        guard let data = png ?? ImageCodec.data(from: image, scale: ImageCodec.scale(ofFileAt: url)) else {
            return false
        }
        copy(png: data)
        return true
    }

    static func copy(string: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(string, forType: .string)
    }

    static func copy(fileURL: URL) {
        copy(fileURLs: [fileURL])
    }

    static func copy(fileURLs: [URL]) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.writeObjects(fileURLs.map { $0 as NSURL })
    }

    private static let annotationType = NSPasteboard.PasteboardType(AnnotationClipboard.pasteboardType)

    static func copy(annotation: Annotation) async throws {
        let data = try await Task.detached { try AnnotationClipboard.data(for: annotation) }.value
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setData(data, forType: annotationType)
    }

    static func annotation() throws -> Annotation? {
        guard let data = NSPasteboard.general.data(forType: annotationType) else {
            return nil
        }
        return try AnnotationClipboard.annotation(from: data)
    }

    private static let imageFiles: [NSPasteboard.ReadingOptionKey: Any] = [
        .urlReadingFileURLsOnly: true,
        .urlReadingContentsConformToTypes: [UTType.image.identifier],
    ]

    static func hasImages(on pasteboard: NSPasteboard) -> Bool {
        if pasteboard.canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) {
            return pasteboard.canReadObject(forClasses: [NSURL.self], options: imageFiles)
        }
        return imageType(on: pasteboard) != nil
    }

    static func images(on pasteboard: NSPasteboard) -> [Data] {
        if pasteboard.canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) {
            let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: imageFiles) as? [URL] ?? []
            return urls.compactMap { url in
                do {
                    return try Data(contentsOf: url)
                } catch {
                    Toast.error("Couldn't read \(url.lastPathComponent): \(error.localizedDescription)")
                    return nil
                }
            }
        }
        return imageType(on: pasteboard).flatMap { pasteboard.data(forType: $0) }.map { [$0] } ?? []
    }

    private static func imageType(on pasteboard: NSPasteboard) -> NSPasteboard.PasteboardType? {
        let types = pasteboard.types ?? []
        if types.contains(.png) {
            return .png
        }
        return types.first { UTType($0.rawValue)?.conforms(to: .image) == true }
    }
}

@MainActor
enum Sound {
    private static let shutter = systemSound(at: "/System/Library/Components/CoreAudio.component/Contents/SharedSupport/SystemSounds/system/Screen Capture.aif")

    static func capture() {
        if let shutter {
            AudioServicesPlaySystemSound(shutter)
        }
    }

    private static func systemSound(at path: String) -> SystemSoundID? {
        var sound: SystemSoundID = 0
        guard AudioServicesCreateSystemSoundID(URL(filePath: path) as CFURL, &sound) == kAudioServicesNoError else {
            return nil
        }
        var followsInterfaceSoundSetting: UInt32 = 0
        let size = UInt32(MemoryLayout<UInt32>.size)
        AudioServicesSetProperty(kAudioServicesPropertyIsUISound, UInt32(MemoryLayout<SystemSoundID>.size), &sound, size, &followsInterfaceSoundSetting)
        return sound
    }
}
