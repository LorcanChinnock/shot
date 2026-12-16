import AppKit
import Observation
import ShotCore
import UniformTypeIdentifiers

extension StickerLibrary {
    static let app = StickerLibrary(bundleID: Bundle.main.bundleIdentifier ?? "dev.lorcan.Shot.dev")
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
        panel.allowedContentTypes = [.image]
        panel.message = String(localized: "Choose a picture to keep as a sticker")
        guard panel.runModal() == .OK, let url = panel.url else {
            return nil
        }
        guard let id = try? StickerLibrary.app.add(fileAt: url) else {
            Toast.error("Can't use \(url.lastPathComponent) as a sticker: it isn't an image Shot can read")
            return nil
        }
        if let data = try? Data(contentsOf: url), AnimatedPicture.isTooBig(data) {
            Toast.error("\(url.lastPathComponent) is over 20 MB, so only its first frame shows")
        }
        reload()
        return id
    }

    func remove(_ id: UUID) {
        StickerLibrary.app.remove(id)
        storedRecentStickers = StickerRecents.removing(.mine(id), from: storedRecentStickers)
        reload()
    }

    func shown(_ recents: [Sticker.Source]) -> [Sticker.Source] {
        recents.filter { source in
            if case let .mine(id) = source { yours.contains(id) } else { true }
        }
    }
}
