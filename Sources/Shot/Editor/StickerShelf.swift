import AppKit
import Observation
import ShotCore
import UniformTypeIdentifiers

extension StickerLibrary {
    static let app = StickerLibrary(bundleID: Bundle.main.bundleIdentifier ?? "com.lorcanwashere.Shot.dev")
}

@MainActor @Observable
final class StickerShelf {
    static let shared = StickerShelf()

    private(set) var yours: [UUID]
    private(set) var animated: Set<UUID>
    @ObservationIgnored @Setting(PreferenceKey.editorRecentStickers) private var storedRecentStickers: String

    private init() {
        let ids = StickerLibrary.app.ids()
        yours = ids
        animated = Set(ids.filter(StickerLibrary.app.isAnimated))
    }

    private func reload() {
        yours = StickerLibrary.app.ids()
        animated = Set(yours.filter(StickerLibrary.app.isAnimated))
    }

    var yourSources: [Sticker.Source] { yours.map(Sticker.Source.mine) }

    func save(_ image: CGImage) -> UUID? {
        guard let id = try? StickerLibrary.app.add(image) else {
            Toast.error("Couldn't save that as a sticker")
            return nil
        }
        reload()
        Toast.show("Saved to your stickers")
        return id
    }

    func liftSubject(from image: CGImage) {
        Task {
            do {
                guard let cutOut = try await SubjectLift.lift(image) else {
                    Toast.show("Couldn't find a subject to lift in that image")
                    return
                }
                _ = save(cutOut)
            } catch is CancellationError {
                return
            } catch {
                Toast.error("Couldn't lift the subject from that image")
            }
        }
    }

    func addFromFile() -> UUID? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image, .pdf]
        panel.message = String(localized: "Choose a picture to keep as a sticker")
        guard panel.runModal() == .OK, let url = panel.url else {
            return nil
        }
        guard let id = Self.keep(fileAt: url) else {
            Toast.error("Can't use \(url.lastPathComponent) as a sticker: it isn't an image Shot can read")
            return nil
        }
        if let data = try? Data(contentsOf: url), AnimatedPicture.isTooBig(data) {
            Toast.error("\(url.lastPathComponent) is over 20 MB, so only its first frame shows")
        }
        reload()
        return id
    }

    private static func keep(fileAt url: URL) -> UUID? {
        guard UTType(filenameExtension: url.pathExtension)?.conforms(to: .svg) == true else {
            return try? StickerLibrary.app.add(fileAt: url)
        }
        return vectorData(of: url).flatMap { try? StickerLibrary.app.add(pdf: $0) }
    }

    private static func vectorData(of url: URL) -> Data? {
        guard let image = NSImage(contentsOf: url), image.size.width > 0, image.size.height > 0 else {
            return nil
        }
        let data = NSMutableData()
        var box = CGRect(origin: .zero, size: image.size)
        guard let consumer = CGDataConsumer(data: data), let ctx = CGContext(consumer: consumer, mediaBox: &box, nil) else {
            return nil
        }
        ctx.beginPDFPage(nil)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        image.draw(in: box)
        NSGraphicsContext.restoreGraphicsState()
        ctx.endPDFPage()
        ctx.closePDF()
        return data as Data
    }

    func remove(_ id: UUID) {
        StickerLibrary.app.remove(id) { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) }
        guard !StickerLibrary.app.contains(id) else {
            Toast.error("Couldn't move that sticker to the Trash")
            return
        }
        Toast.show("Sticker moved to the Trash")
        storedRecentStickers = StickerRecents.removing(.mine(id), from: storedRecentStickers)
        reload()
    }

    func shown(_ recents: [Sticker.Source]) -> [Sticker.Source] {
        recents.filter { source in
            if case let .mine(id) = source { yours.contains(id) } else { true }
        }
    }
}
