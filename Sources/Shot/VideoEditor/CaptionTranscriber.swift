import AVFoundation
import os
import ShotCore
import Speech
import Synchronization

private let log = Logger.shot("captions")

enum CaptionTranscriber {
    enum Failure: LocalizedError {
        case denied
        case restricted
        case languageNotSupported
        case notOnDevice
        case unavailable
        case failed(String)

        var errorDescription: String? {
            switch self {
            case .denied: String(localized: "Shot can't use speech recognition. Turn it on in System Settings › Privacy & Security › Speech Recognition.")
            case .restricted: String(localized: "Speech recognition is turned off on this Mac, so Shot can't make captions.")
            case .languageNotSupported: String(localized: "Your Mac's language can't be turned into captions yet.")
            case .notOnDevice: String(localized: "Your Mac needs its speech files for captions. Turn on Dictation in System Settings › Keyboard, then try again. Shot keeps your audio on this Mac.")
            case .unavailable: String(localized: "Speech recognition isn't available right now. Try again in a moment.")
            case .failed(let reason): String(localized: "Couldn't make captions: \(reason)")
            }
        }
    }

    static func authorize() async throws {
        let status = await withCheckedContinuation { continuation in
            switch SFSpeechRecognizer.authorizationStatus() {
            case .notDetermined: SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
            case let known: continuation.resume(returning: known)
            }
        }
        switch status {
        case .authorized: return
        case .restricted: throw Failure.restricted
        case .denied, .notDetermined: throw Failure.denied
        @unknown default: throw Failure.denied
        }
    }

    static func recognizer() throws -> SFSpeechRecognizer {
        guard let recognizer = SFSpeechRecognizer(locale: Locale.current) ?? SFSpeechRecognizer() else {
            throw Failure.languageNotSupported
        }
        guard recognizer.supportsOnDeviceRecognition else {
            throw Failure.notOnDevice
        }
        guard recognizer.isAvailable else {
            throw Failure.unavailable
        }
        return recognizer
    }

    static func words(in source: URL, using recognizer: SFSpeechRecognizer, progress: @escaping @Sendable (Double) -> Void) async throws -> [CaptionWord] {
        let asset = AVURLAsset(url: source)
        let soundTracks = try await asset.loadTracks(withMediaType: .audio)
        guard !soundTracks.isEmpty else {
            return []
        }
        let seconds = try await asset.load(.duration).seconds
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Shot/captions/\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let audio = folder.appendingPathComponent("speech.m4a")
        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            throw Failure.failed(String(localized: "The sound couldn't be read"))
        }
        try await session.export(to: audio, as: .m4a)
        progress(0.2)
        try Task.checkCancellation()
        return try await recognise(audio, duration: seconds, using: recognizer) { progress(0.2 + $0 * 0.8) }
    }

    private static func recognise(_ audio: URL, duration: Double, using recognizer: SFSpeechRecognizer, progress: @escaping @Sendable (Double) -> Void) async throws -> [CaptionWord] {
        let request = SFSpeechURLRecognitionRequest(url: audio)
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true
        request.addsPunctuation = true
        request.taskHint = .dictation
        let run = Run()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[CaptionWord], any Error>) in
                run.begin(continuation)
                let task = recognizer.recognitionTask(with: request) { result, error in
                    if let result {
                        let transcribed = words(of: result.bestTranscription)
                        run.hear(transcribed, endsUtterance: result.isFinal || result.speechRecognitionMetadata != nil)
                        if result.isFinal {
                            run.finish(.success(run.words))
                            return
                        }
                        if duration > 0, let last = transcribed.last {
                            progress(min(1, last.end / duration))
                        }
                    }
                    if let error {
                        run.finish(run.outcome(of: error as NSError))
                    }
                }
                run.set(task)
            }
        } onCancel: {
            run.cancel()
        }
    }

    static func words(of transcription: SFTranscription) -> [CaptionWord] {
        let formatted = transcription.formattedString as NSString
        var previousEnd = 0
        return transcription.segments.compactMap { segment in
            let range = segment.substringRange
            guard range.location != NSNotFound, range.location >= previousEnd, NSMaxRange(range) <= formatted.length else {
                return nil
            }
            let leading = formatted.substring(with: NSRange(location: previousEnd, length: range.location - previousEnd))
            previousEnd = NSMaxRange(range)
            return CaptionWord(text: segment.substring, leading: leading, start: segment.timestamp, end: segment.timestamp + segment.duration)
        }
    }

    private final class Run: @unchecked Sendable {
        private struct State {
            var continuation: CheckedContinuation<[CaptionWord], any Error>?
            var task: Held?
            var transcript = CaptionTranscript()
            var cancelled = false
        }

        private struct Held: @unchecked Sendable {
            let task: SFSpeechRecognitionTask
        }

        private let state = Mutex(State())

        func begin(_ continuation: CheckedContinuation<[CaptionWord], any Error>) {
            let cancelled = state.withLock { state in
                if !state.cancelled {
                    state.continuation = continuation
                }
                return state.cancelled
            }
            if cancelled {
                continuation.resume(throwing: CancellationError())
            }
        }

        func set(_ task: SFSpeechRecognitionTask) {
            let held = Held(task: task)
            let cancelled = state.withLock { state in
                state.task = held
                return state.cancelled
            }
            if cancelled {
                task.cancel()
                finish(.failure(CancellationError()))
            }
        }

        var words: [CaptionWord] { state.withLock { $0.transcript.words } }

        func hear(_ words: [CaptionWord], endsUtterance: Bool) {
            state.withLock { $0.transcript.hear(words, endsUtterance: endsUtterance) }
        }

        func cancel() {
            let task = state.withLock { state in
                state.cancelled = true
                return state.task
            }
            task?.task.cancel()
            finish(.failure(CancellationError()))
        }

        func outcome(of error: NSError) -> Result<[CaptionWord], any Error> {
            if state.withLock({ $0.cancelled }) {
                return .failure(CancellationError())
            }
            log.error("Recognition ended with \(error.domain, privacy: .public) \(error.code, privacy: .public): \(error.localizedDescription, privacy: .public)")
            let heard = state.withLock { state in
                state.transcript.finish()
                return state.transcript.words
            }
            if !heard.isEmpty || error.domain == "kAFAssistantErrorDomain" && error.code == 1110 {
                return .success(heard)
            }
            return .failure(Failure.failed(error.localizedDescription))
        }

        func finish(_ result: Result<[CaptionWord], any Error>) {
            let continuation = state.withLock { state -> CheckedContinuation<[CaptionWord], any Error>? in
                defer { state.continuation = nil }
                return state.continuation
            }
            continuation?.resume(with: result)
        }
    }
}
