import CoreGraphics
import Foundation
import os

private let log = Logger.shot("projects")

public enum VersionWriter {
    public enum Failure: Error {
        case draw
        case encode
        case write(any Error)
    }

    public struct RenderedImage: @unchecked Sendable {
        public let image: CGImage
        public let file: Data
    }

    public struct SavedImage: Sendable {
        public let url: URL
        public let png: Data
        public let original: URL
    }

    public static func nextVersionURL(of url: URL, savedAs format: ImageFormat, exists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }) -> URL {
        let ext = keepsExtension(of: url, savedAs: format) ? url.pathExtension : format.fileExtension
        return VersionNaming.nextVersionURL(of: url.deletingPathExtension().appendingPathExtension(ext), exists: exists)
    }

    static func keepsExtension(of url: URL, savedAs format: ImageFormat) -> Bool {
        (format == .png ? ["png"] : ["jpg", "jpeg"]).contains(url.pathExtension.lowercased())
    }

    public static func render(_ document: EditorDocument, scale: CGFloat, as format: ImageFormat, projectID: String? = nil, atOneX: Bool = false) throws(Failure) -> RenderedImage {
        guard var image = AnnotationRenderer.flatten(document) else {
            throw .draw
        }
        if atOneX {
            image = ImageCodec.downscaled(image, scale: scale)
        }
        guard let file = ImageCodec.data(from: image, scale: atOneX ? 1 : scale, format: format, windowShadow: document.usesWindowShadow, projectID: projectID) else {
            throw .encode
        }
        return RenderedImage(image: image, file: file)
    }

    public static func saveImage(
        _ document: EditorDocument, of original: URL, pristine: URL? = nil, overwriting: Bool = false, scale: CGFloat, projects: ProjectStore? = nil
    ) throws(Failure) -> SavedImage {
        let format = ImageFormat(fileExtension: original.pathExtension)
        let overwrites = overwriting && projects != nil && keepsExtension(of: original, savedAs: format)
        var base = pristine ?? original
        if overwrites, pristine == nil, let projects {
            do {
                base = try projects.keepOriginal(copying: original)
            } catch {
                throw .write(error)
            }
        }
        let projectID = projects == nil ? nil : ProjectKey.newID()
        let rendered = try render(document, scale: scale, as: format, projectID: projectID)
        let png: Data
        if format == .png {
            png = rendered.file
        } else {
            guard let data = ImageCodec.data(from: rendered.image, scale: scale, format: .png, windowShadow: document.usesWindowShadow) else {
                throw .encode
            }
            png = data
        }
        let destination = overwrites ? original : nextVersionURL(of: original, savedAs: format)
        do {
            try rendered.file.write(to: destination, options: .atomic)
        } catch {
            throw .write(error)
        }
        keep(document.snapshot, of: destination, id: projectID, original: base, in: projects)
        return SavedImage(url: destination, png: png, original: base)
    }

    public static func revert(_ file: URL, to pristine: URL) throws {
        let copy = file.deletingLastPathComponent().appendingPathComponent(".\(UUID().uuidString).\(file.pathExtension)")
        try FileManager.default.copyItem(at: pristine, to: copy)
        do {
            _ = try FileManager.default.replaceItemAt(file, withItemAt: copy)
        } catch {
            try? FileManager.default.removeItem(at: copy)
            throw error
        }
    }

    static func keep(_ layers: EditorSnapshot, of url: URL, id: String?, original: URL, in projects: ProjectStore?) {
        guard let projects else {
            return
        }
        do {
            try projects.save(layers, for: url, id: id, original: original)
        } catch {
            log.error("Couldn't keep the layers of \(url.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }

    public static func layers(of url: URL, in projects: ProjectStore) -> (original: URL, layers: EditorSnapshot)? {
        guard let project = projects.project(for: url, as: EditorSnapshot.self), let layers = project.document,
              let kept = project.entry.original, let original = kept.locate(),
              let found = ProjectFile(at: original, bookmark: false), kept.matches(found), original.standardizedFileURL != url.standardizedFileURL
        else {
            return nil
        }
        if projects.keeps(original), !(ProjectFile(at: url, bookmark: false).map(project.entry.file.matches) ?? false) {
            return nil
        }
        return (original, layers)
    }

    public static func savedLayers(of url: URL, in projects: ProjectStore?) -> (original: URL, image: CGImage, layers: EditorSnapshot)? {
        if let projects, let project = layers(of: url, in: projects), let image = ImageCodec.image(at: project.original) {
            return (project.original, image, project.layers)
        }
        return nil
    }

    public static func videoCopyURL(of original: URL, prefix: String, date: Date = Date()) -> URL {
        FileNaming.uniqueURL(in: original.deletingLastPathComponent(), date: date, pathExtension: VersionNaming.videoCopyExtension(of: original), prefix: prefix)
    }

    public static func videoPlan(for project: Project, of original: URL) -> VideoExportPlan {
        VideoExportPlan.copy(of: project, as: VersionNaming.videoCopyExtension(of: original) == "mov" ? .mov : .mp4)
    }

    @discardableResult
    public static func writeVideo(
        _ plan: VideoExportPlan, of project: Project, original: URL, to output: URL, projects: ProjectStore? = nil,
        progress: @escaping @Sendable (Double) -> Void = { _ in }
    ) async throws -> VideoExportPlan.Outcome {
        let outcome = try await plan.run(to: output, progress: progress)
        keep(project, of: output, original: original, in: projects)
        return outcome
    }

    static func keep(_ project: Project, of url: URL, original: URL, in projects: ProjectStore?) {
        guard let projects else {
            return
        }
        do {
            var id: String?
            if ProjectKey.stamps(pathExtension: url.pathExtension) {
                let minted = ProjectKey.newID()
                try ProjectStamp.stamp(movieAt: url, id: minted)
                id = minted
            }
            try projects.save(project, for: url, id: id, original: original)
        } catch {
            log.error("Couldn't keep the project of \(url.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }

    public struct ReopenedVideo: Sendable {
        public let original: URL
        public let project: Project
        public let missing: [URL]
    }

    public static func project(of url: URL, in projects: ProjectStore) -> ReopenedVideo? {
        guard let stored = projects.project(for: url, as: Project.self), let project = stored.document,
              let kept = stored.entry.original, let original = kept.locate(),
              let found = ProjectFile(at: original, bookmark: false), kept.matches(found), original.standardizedFileURL != url.standardizedFileURL
        else {
            return nil
        }
        let was = URL(fileURLWithPath: kept.path)
        var located: [URL: URL] = [:]
        var missing: [URL] = []
        for source in Set(project.tracks.flatMap(\.clips).map(\.source)) {
            if let now = locate(source, recordingWas: was, isNow: original) {
                located[source] = now
            } else {
                missing.append(source)
            }
        }
        var relocated = project
        for track in relocated.tracks.indices {
            for clip in relocated.tracks[track].clips.indices {
                let source = relocated.tracks[track].clips[clip].source
                relocated.tracks[track].clips[clip].source = located[source] ?? source
            }
        }
        guard let reopened = relocated.removingClips(from: Set(missing)) else {
            return nil
        }
        return ReopenedVideo(original: original, project: reopened, missing: missing.sorted { $0.path < $1.path })
    }

    private static func locate(_ source: URL, recordingWas was: URL, isNow now: URL) -> URL? {
        let path = source.standardizedFileURL.path
        if path == was.standardizedFileURL.path {
            return now
        }
        if FileManager.default.fileExists(atPath: path) {
            return source
        }
        let folder = was.deletingLastPathComponent().standardizedFileURL.path + "/"
        guard path.hasPrefix(folder) else {
            return nil
        }
        let moved = now.deletingLastPathComponent().appendingPathComponent(String(path.dropFirst(folder.count)))
        return FileManager.default.fileExists(atPath: moved.path) ? moved : nil
    }
}
