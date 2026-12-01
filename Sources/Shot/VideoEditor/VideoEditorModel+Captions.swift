import AppKit
import os
import ShotCore
import UniformTypeIdentifiers

private let log = Logger.shot("captions")

extension VideoEditorModel {
    var hasCaptions: Bool { project.captionsTrackIndex != nil }

    var canMakeCaptions: Bool {
        captions.isWorking || (!isExporting && !isVoiceoverBusy && !project.captionSources.isEmpty)
    }

    static let busyReason: LocalizedStringResource = "Captions are being made. Wait for them to finish, or cancel them, first."

    func holdsExportForCaptions() -> Bool {
        guard captions.isWorking else {
            return false
        }
        Toast.show(Self.busyReason)
        return true
    }

    func toggleCaptions() {
        if captions.isWorking {
            cancelCaptions()
        } else {
            makeCaptions()
        }
    }

    func cancelCaptions() {
        captionTask?.cancel()
        captionTask = nil
        captions = .idle
    }

    private func makeCaptions() {
        guard captionTask == nil, !isExporting, !isVoiceoverBusy else {
            return
        }
        let sources = project.captionSources
        guard !sources.isEmpty else {
            Toast.show("There's no sound to make captions from")
            return
        }
        captions = .working(0)
        captionTask = Task {
            let outcome = await Self.recognise(sources) { fraction in
                Task { @MainActor in
                    if self.captions.isWorking {
                        self.captions = .working(fraction)
                    }
                }
            }
            guard !Task.isCancelled else {
                return
            }
            captionTask = nil
            captions = .idle
            switch outcome {
            case .success(let recognised): placeCaptions(recognised)
            case .failure(let error):
                log.error("Captions failed: \(error.localizedDescription, privacy: .public)")
                Toast.error(error.localizedDescription)
            }
        }
    }

    nonisolated private static func recognise(_ sources: [URL], progress: @escaping @Sendable (Double) -> Void) async -> Result<[URL: [CaptionWord]], any Error> {
        do {
            try await CaptionTranscriber.authorize()
            let recognizer = try CaptionTranscriber.recognizer()
            var recognised: [URL: [CaptionWord]] = [:]
            for (index, source) in sources.enumerated() {
                try Task.checkCancellation()
                let share = 1 / Double(sources.count)
                recognised[source] = try await CaptionTranscriber.words(in: source, using: recognizer) { fraction in
                    progress((Double(index) + fraction) * share)
                }
            }
            return .success(recognised)
        } catch {
            return .failure(error)
        }
    }

    private func placeCaptions(_ recognised: [URL: [CaptionWord]]) {
        let lines = Captions.lines(from: project.captionWords(from: recognised))
        guard let captioned = project.settingCaptions(lines) else {
            Toast.show("Couldn't hear any speech to make captions from")
            return
        }
        guard replaceProject(with: captioned) else {
            log.error("Captions couldn't be added: the editor was busy")
            Toast.error("Couldn't add the captions because the editor was busy. Try again.")
            return
        }
        selectClip(project.captionClips.first?.id)
        log.notice("Made \(lines.count, privacy: .public) captions")
    }

    func setCaptionText(_ id: UUID, to string: String) {
        guard !string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }
        setAnnotationText(id, to: string)
    }

    func saveCaptionFile() {
        guard let file = project.captionFile else {
            return
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "srt") ?? .plainText]
        panel.nameFieldStringValue = fileURL.deletingPathExtension().lastPathComponent + ".srt"
        panel.directoryURL = fileURL.deletingLastPathComponent()
        NSApp.activate()
        guard panel.runModal() == .OK, let destination = panel.url else {
            return
        }
        do {
            try Data(file.utf8).write(to: destination, options: .atomic)
            Toast.show("Saved the caption file", reveal: destination)
        } catch {
            Toast.error("Couldn't save the caption file: \(error.localizedDescription)")
        }
    }
}
