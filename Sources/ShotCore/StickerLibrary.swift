import CoreGraphics
import Foundation
import Synchronization

public struct StickerLibrary: Sendable {
    public enum LibraryError: Error, Equatable {
        case notAnImage
        case empty
        case couldNotWrite
    }

    public enum Format: String, CaseIterable, Sendable {
        case png, pdf
    }

    enum Picture: Sendable {
        case bitmap(CGImage)
        case vector(Data)
    }

    public static let maxSide = 512

    public let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    public init(bundleID: String) {
        self.init(folder: AppSupport.folder(bundleID: bundleID).appendingPathComponent("Stickers", isDirectory: true))
    }

    public func url(for id: UUID, format: Format = .png) -> URL {
        folder.appendingPathComponent(Self.fileName(for: id, format: format))
    }

    public static func fileName(for id: UUID, format: Format = .png) -> String {
        id.uuidString + "." + format.rawValue
    }

    public static func id(ofFileNamed name: String) -> UUID? {
        let url = URL(fileURLWithPath: name)
        guard let format = Format(rawValue: url.pathExtension), let id = UUID(uuidString: url.deletingPathExtension().lastPathComponent),
              fileName(for: id, format: format) == url.lastPathComponent else {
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
        Format.allCases.contains { FileManager.default.fileExists(atPath: url(for: id, format: $0).path) }
    }

    @discardableResult
    public func add(_ image: CGImage, id: UUID = UUID()) throws -> UUID {
        guard let square = Self.prepared(image), let data = ImageCodec.data(from: square, scale: 1, format: .png) else {
            throw LibraryError.empty
        }
        return try write(data, id: id, format: .png)
    }

    @discardableResult
    public func add(pdf data: Data, id: UUID = UUID()) throws -> UUID {
        guard VectorSticker.page(of: data) != nil else {
            throw LibraryError.notAnImage
        }
        guard let square = VectorSticker.prepared(data) else {
            throw LibraryError.empty
        }
        return try write(square, id: id, format: .pdf)
    }

    @discardableResult
    public func add(fileAt file: URL) throws -> UUID {
        guard let data = try? Data(contentsOf: file) else {
            throw LibraryError.notAnImage
        }
        if VectorSticker.isPDF(data) {
            return try add(pdf: data)
        }
        guard let image = ImageCodec.image(from: data) else {
            throw LibraryError.notAnImage
        }
        return try add(image)
    }

    private func write(_ data: Data, id: UUID, format: Format) throws -> UUID {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: url(for: id, format: format), options: .atomic)
        } catch {
            throw LibraryError.couldNotWrite
        }
        Self.loaded.withLock { $0[url(for: id)] = nil }
        return id
    }

    public func remove(_ id: UUID) {
        for format in Format.allCases {
            try? FileManager.default.removeItem(at: url(for: id, format: format))
        }
        Self.loaded.withLock { $0[url(for: id)] = nil }
        StickerArt.forget(.mine(id))
    }

    func picture(for id: UUID) -> Picture? {
        let key = url(for: id)
        if let known = Self.loaded.withLock({ $0[key] }) {
            return known
        }
        guard let picture = read(id) else {
            return nil
        }
        Self.loaded.withLock { cache in
            if cache.count >= Self.maxLoaded {
                cache.removeAll()
            }
            cache[key] = picture
        }
        return picture
    }

    private func read(_ id: UUID) -> Picture? {
        if let data = try? Data(contentsOf: url(for: id, format: .pdf)) {
            return VectorSticker.page(of: data) == nil ? nil : .vector(data)
        }
        guard let data = try? Data(contentsOf: url(for: id)), let image = ImageCodec.image(from: data) else {
            return nil
        }
        return .bitmap(image)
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
    private static let loaded = Mutex<[URL: Picture]>([:])
}
