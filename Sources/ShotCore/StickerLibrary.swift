import CoreGraphics
import Foundation
import Synchronization

public struct StickerLibrary: Sendable {
    public enum LibraryError: Error, Equatable {
        case notAnImage
        case empty
        case couldNotWrite
    }

    public static let maxSide = 512
    public static let fileExtension = "png"
    public static let animationExtension = "gif"

    public let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    public init(bundleID: String) {
        self.init(folder: AppSupport.folder(bundleID: bundleID).appendingPathComponent("Stickers", isDirectory: true))
    }

    public func url(for id: UUID) -> URL {
        folder.appendingPathComponent(Self.fileName(for: id))
    }

    public func animationURL(for id: UUID) -> URL {
        folder.appendingPathComponent(id.uuidString + "." + Self.animationExtension)
    }

    public func isAnimated(_ id: UUID) -> Bool {
        FileManager.default.fileExists(atPath: animationURL(for: id).path)
    }

    func animation(for id: UUID) -> AnimatedPicture? {
        guard let data = try? Data(contentsOf: animationURL(for: id)), let framing = AnimatedPicture.squareFraming(of: data) else {
            return nil
        }
        return AnimatedPicture(data: data, framing: framing)
    }

    public static func fileName(for id: UUID) -> String {
        id.uuidString + "." + fileExtension
    }

    public static func id(ofFileNamed name: String) -> UUID? {
        let url = URL(fileURLWithPath: name)
        guard url.pathExtension.lowercased() == fileExtension, let id = UUID(uuidString: url.deletingPathExtension().lastPathComponent),
              fileName(for: id) == url.lastPathComponent else {
            return nil
        }
        return id
    }

    public func ids() -> [UUID] {
        let keys: [URLResourceKey] = [.creationDateKey]
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys, options: .skipsHiddenFiles)) ?? []
        return files
            .compactMap { file -> (UUID, Date)? in
                guard let id = Self.id(ofFileNamed: file.lastPathComponent) else {
                    return nil
                }
                return (id, (try? file.resourceValues(forKeys: Set(keys)).creationDate) ?? .distantPast)
            }
            .sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0.uuidString < $1.0.uuidString }
            .map(\.0)
    }

    public func contains(_ id: UUID) -> Bool {
        FileManager.default.fileExists(atPath: url(for: id).path)
    }

    @discardableResult
    public func add(_ image: CGImage, id: UUID = UUID()) throws -> UUID {
        guard let square = Self.prepared(image), let data = ImageCodec.data(from: square, scale: 1, format: .png) else {
            throw LibraryError.empty
        }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: url(for: id), options: .atomic)
        } catch {
            throw LibraryError.couldNotWrite
        }
        Self.loaded.withLock { $0[url(for: id)] = nil }
        return id
    }

    @discardableResult
    public func add(fileAt file: URL) throws -> UUID {
        guard let data = try? Data(contentsOf: file), let image = ImageCodec.image(from: data) else {
            throw LibraryError.notAnImage
        }
        guard data.count <= AnimatedPicture.maxFileBytes, let framing = AnimatedPicture.squareFraming(of: data),
              let first = AnimatedPicture(data: data, framing: framing)?.frame(at: 0)?.image else {
            return try add(image)
        }
        return try add(animated: data, showingFirst: first)
    }

    private func add(animated data: Data, showingFirst first: CGImage, id: UUID = UUID()) throws -> UUID {
        let side = min(first.width, Self.maxSide)
        guard let canvas = CGContext.bitmap(width: side, height: side, format: .sRGB) else {
            throw LibraryError.couldNotWrite
        }
        canvas.interpolationQuality = .high
        canvas.draw(first, in: CGRect(x: 0, y: 0, width: side, height: side))
        guard let still = canvas.makeImage(), let png = ImageCodec.data(from: still, scale: 1, format: .png) else {
            throw LibraryError.couldNotWrite
        }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: animationURL(for: id), options: .atomic)
            try png.write(to: url(for: id), options: .atomic)
        } catch {
            try? FileManager.default.removeItem(at: animationURL(for: id))
            throw LibraryError.couldNotWrite
        }
        return id
    }

    public func remove(_ id: UUID) {
        let file = url(for: id)
        try? FileManager.default.removeItem(at: file)
        try? FileManager.default.removeItem(at: animationURL(for: id))
        Self.loaded.withLock { $0[file] = nil }
        StickerArt.forget(.mine(id))
    }

    public func image(for id: UUID) -> CGImage? {
        let file = url(for: id)
        if let known = Self.loaded.withLock({ $0[file] }) {
            return known
        }
        guard let data = try? Data(contentsOf: file), let image = ImageCodec.image(from: data) else {
            return nil
        }
        Self.loaded.withLock { cache in
            if cache.count >= Self.maxLoaded {
                cache.removeAll()
            }
            cache[file] = image
        }
        return image
    }

    public static func prepared(_ image: CGImage) -> CGImage? {
        guard image.width > 0, image.height > 0, let canvas = CGContext.bitmap(width: image.width, height: image.height, format: .sRGB) else {
            return nil
        }
        canvas.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        guard let visible = canvas.makeBitmap()?.visibleBounds, let trimmed = image.cropping(to: visible) else {
            return nil
        }
        let longer = max(trimmed.width, trimmed.height)
        let side = min(longer, maxSide)
        let fit = CGFloat(side) / CGFloat(longer)
        let size = CGSize(width: max(1, (CGFloat(trimmed.width) * fit).rounded()), height: max(1, (CGFloat(trimmed.height) * fit).rounded()))
        guard let ctx = CGContext.bitmap(width: side, height: side, format: .sRGB) else {
            return nil
        }
        ctx.interpolationQuality = .high
        ctx.draw(trimmed, in: CGRect(x: ((CGFloat(side) - size.width) / 2).rounded(), y: ((CGFloat(side) - size.height) / 2).rounded(), width: size.width, height: size.height))
        return ctx.makeImage()
    }

    private static let maxLoaded = 32
    private static let loaded = Mutex<[URL: CGImage]>([:])
}
