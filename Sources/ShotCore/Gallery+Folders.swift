import Foundation

public struct GalleryMove {
    public var moved: [(from: URL, to: URL)] = []
    public var taken: [URL] = []
    public var failed: [URL] = []
}

public enum GalleryFolderError: Error, Equatable {
    case invalidName
    case exists
    case intoItself
    case missing
    case failed
}

extension Gallery {
    static let maxFolderName = 120

    public static func folderName(_ typed: String) -> String? {
        let name = String(typed.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
            .prefix(maxFolderName))
        guard !name.isEmpty, !name.hasPrefix(".") else {
            return nil
        }
        return name
    }

    public static func folderURL(_ path: String, in root: URL) -> URL {
        path.split(separator: "/").reduce(root) { $0.appendingPathComponent(String($1), isDirectory: true) }
    }

    public static func folderPath(_ name: String, in parent: String) -> String {
        parent.isEmpty ? name : parent + "/" + name
    }

    public static func parentFolder(of path: String) -> String {
        path.split(separator: "/").dropLast().joined(separator: "/")
    }

    public static func ancestors(of path: String) -> [String] {
        let names = path.split(separator: "/")
        return names.indices.dropLast().map { names[...$0].joined(separator: "/") }
    }

    public static func folderLeaf(of path: String) -> String {
        path.split(separator: "/").last.map(String.init) ?? ""
    }

    public static func folder(_ path: String, isIn folder: String) -> Bool {
        path == folder || path.hasPrefix(folder + "/")
    }

    public static func captureFolder(in root: URL, subfolder: String, fileManager: FileManager = .default) -> URL {
        let names = subfolder.split(separator: "/").map(String.init)
        guard !names.isEmpty, names.allSatisfy({ !$0.hasPrefix(".") }) else {
            return root
        }
        let folder = folderURL(subfolder, in: root)
        var isDirectory: ObjCBool = false
        return fileManager.fileExists(atPath: folder.path, isDirectory: &isDirectory) && isDirectory.boolValue ? folder : root
    }

    public static func relocated(_ subfolder: String, from old: String, to new: String) -> String {
        folder(subfolder, isIn: old) ? new + subfolder.dropFirst(old.count) : subfolder
    }

    public static func contents(of path: String, items: [GalleryItem], folders: [String]) -> (captures: Int, folders: Int) {
        (items.filter { folder($0.folder, isIn: path) }.count, folders.filter { $0 != path && folder($0, isIn: path) }.count)
    }

    public static func movePlan(_ files: [URL], to destination: URL, exists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }) -> (moves: [(from: URL, to: URL)], taken: [URL]) {
        let folder = destination.standardizedFileURL.path
        var moves: [(from: URL, to: URL)] = []
        var taken: [URL] = []
        var claimed: Set<String> = []
        for file in files {
            guard file.deletingLastPathComponent().standardizedFileURL.path != folder else {
                continue
            }
            let target = destination.appendingPathComponent(file.lastPathComponent)
            let key = target.lastPathComponent.lowercased()
            if claimed.contains(key) || exists(target) {
                taken.append(file)
                continue
            }
            claimed.insert(key)
            moves.append((from: file, to: target))
        }
        return (moves, taken)
    }

    public static func move(_ files: [URL], to destination: URL, fileManager: FileManager = .default) -> GalleryMove {
        var result = GalleryMove()
        do {
            try fileManager.createDirectory(at: destination, withIntermediateDirectories: true)
        } catch {
            result.failed = files
            return result
        }
        let plan = movePlan(files, to: destination) { fileManager.fileExists(atPath: $0.path) }
        result.taken = plan.taken
        for move in plan.moves {
            do {
                try fileManager.moveItem(at: move.from, to: move.to)
                result.moved.append(move)
            } catch {
                result.failed.append(move.from)
            }
        }
        return result
    }

    public static func createFolder(_ typed: String, in parent: String, root: URL, fileManager: FileManager = .default) throws -> String {
        guard let name = folderName(typed) else {
            throw GalleryFolderError.invalidName
        }
        let path = folderPath(name, in: parent)
        let url = folderURL(path, in: root)
        guard !fileManager.fileExists(atPath: url.path) else {
            throw GalleryFolderError.exists
        }
        do {
            try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
        } catch {
            throw GalleryFolderError.failed
        }
        return path
    }

    public static func renameFolder(_ path: String, to typed: String, root: URL, fileManager: FileManager = .default) throws -> String {
        guard let name = folderName(typed) else {
            throw GalleryFolderError.invalidName
        }
        return try relocate(path, to: folderPath(name, in: parentFolder(of: path)), root: root, fileManager: fileManager)
    }

    public static func moveFolder(_ path: String, into parent: String, root: URL, fileManager: FileManager = .default) throws -> String {
        guard !folder(parent, isIn: path) else {
            throw GalleryFolderError.intoItself
        }
        return try relocate(path, to: folderPath(folderLeaf(of: path), in: parent), root: root, fileManager: fileManager)
    }

    public static func trashFolder(_ path: String, root: URL, fileManager: FileManager = .default) throws {
        let url = folderURL(path, in: root)
        guard fileManager.fileExists(atPath: url.path) else {
            throw GalleryFolderError.missing
        }
        do {
            try fileManager.trashItem(at: url, resultingItemURL: nil)
        } catch {
            throw GalleryFolderError.failed
        }
    }

    private static func relocate(_ path: String, to new: String, root: URL, fileManager: FileManager) throws -> String {
        let from = folderURL(path, in: root), to = folderURL(new, in: root)
        guard fileManager.fileExists(atPath: from.path) else {
            throw GalleryFolderError.missing
        }
        guard new != path else {
            return path
        }
        guard !fileManager.fileExists(atPath: to.path) || to.path.lowercased() == from.path.lowercased() else {
            throw GalleryFolderError.exists
        }
        do {
            try fileManager.moveItem(at: from, to: to)
        } catch {
            throw GalleryFolderError.failed
        }
        return new
    }
}
