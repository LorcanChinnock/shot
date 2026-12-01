import AVFoundation
import os
import ShotCore

private let log = Logger.shot("voiceover")

@MainActor
final class VoiceoverRecorder {
    enum Failure: LocalizedError {
        case denied
        case noMicrophone
        case unavailable(String)
        case notStarted

        var errorDescription: String? {
            switch self {
            case .denied: String(localized: "Shot can't use the microphone. Turn it on in System Settings › Privacy & Security › Microphone.")
            case .noMicrophone: String(localized: "No microphone found")
            case .unavailable(let name): String(localized: "\(name) is unavailable")
            case .notStarted: String(localized: "The microphone didn't start recording")
            }
        }
    }

    static var folder: URL {
        AppSupport.folder(bundleID: Bundle.main.bundleIdentifier ?? "dev.lorcan.Shot.dev").appendingPathComponent("Voiceovers", isDirectory: true)
    }

    private let session = AVCaptureSession()
    private let output = AVCaptureAudioFileOutput()
    private let delegate = FileDelegate()
    private let levels = AVCaptureAudioDataOutput()
    private let listener = LiveListener()
    private(set) var file: URL?
    private var watchers: [NSObjectProtocol] = []

    var liveWaveform: Waveform { listener.waveform }

    func prepare(deviceID: String) async throws {
        guard await AVCaptureDevice.requestAccess(for: .audio) else {
            throw Failure.denied
        }
        guard let device = CaptureDevices.device(id: deviceID, for: .audio) else {
            throw Failure.noMicrophone
        }
        do {
            let input = try AVCaptureDeviceInput(device: device)
            guard session.canAddInput(input), session.canAddOutput(output) else {
                throw Failure.unavailable(device.localizedName)
            }
            session.addInput(input)
            session.addOutput(output)
            if session.canAddOutput(levels) {
                levels.setSampleBufferDelegate(listener, queue: listener.queue)
                session.addOutput(levels)
            }
        } catch let failure as Failure {
            throw failure
        } catch {
            throw Failure.unavailable(device.localizedName)
        }
        output.audioSettings = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 48_000,
            AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 128_000,
        ]
        for name in [AVCaptureSession.runtimeErrorNotification, AVCaptureSession.wasInterruptedNotification, AVCaptureSession.interruptionEndedNotification] {
            watchers.append(NotificationCenter.default.addObserver(forName: name, object: session, queue: .main) { note in
                let error = (note.userInfo?[AVCaptureSessionErrorKey] as? Error)?.localizedDescription ?? "none"
                log.error("Microphone session \(name.rawValue, privacy: .public): \(error, privacy: .public)")
            })
        }
        let box = SessionBox(session: session)
        await Task.detached { box.session.startRunning() }.value
        guard session.isRunning else {
            throw Failure.unavailable(device.localizedName)
        }
    }

    static func newFile() -> URL {
        folder.appendingPathComponent("Voiceover \(UUID().uuidString).m4a")
    }

    func start(to url: URL) async throws {
        try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        file = url
        listener.listen()
        let started = await withCheckedContinuation { continuation in
            delegate.onStart = { continuation.resume(returning: $0) }
            output.startRecording(to: url, outputFileType: .m4a, recordingDelegate: delegate)
        }
        guard started else {
            throw Failure.notStarted
        }
    }

    func finish() async -> (url: URL, error: Error?)? {
        guard let file else {
            close()
            return nil
        }
        let error: Error? = output.isRecording ? await withCheckedContinuation { continuation in
            delegate.onFinish = { continuation.resume(returning: $0) }
            output.stopRecording()
        } : nil
        close()
        return (file, error)
    }

    func cancel() {
        if output.isRecording {
            delegate.onFinish = { [file] _ in
                if let file {
                    try? FileManager.default.removeItem(at: file)
                }
            }
            output.stopRecording()
        } else if let file {
            try? FileManager.default.removeItem(at: file)
        }
        close()
    }

    private func close() {
        watchers.forEach(NotificationCenter.default.removeObserver)
        watchers = []
        let box = SessionBox(session: session)
        Task.detached { box.session.stopRunning() }
    }
}

private final class FileDelegate: NSObject, AVCaptureFileOutputRecordingDelegate, @unchecked Sendable {
    var onStart: ((Bool) -> Void)?
    var onFinish: ((Error?) -> Void)?

    func fileOutput(_ output: AVCaptureFileOutput, didStartRecordingTo fileURL: URL, from connections: [AVCaptureConnection]) {
        DispatchQueue.main.async { [self] in
            onStart?(true)
            onStart = nil
        }
    }

    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL, from connections: [AVCaptureConnection], error: Error?) {
        let failed = (error as NSError?).map { ($0.userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool) != true } ?? false
        let reported = failed ? error : nil
        DispatchQueue.main.async { [self] in
            if let onStart {
                onStart(false)
                self.onStart = nil
            }
            onFinish?(reported)
            onFinish = nil
        }
    }
}

private final class LiveListener: NSObject, AVCaptureAudioDataOutputSampleBufferDelegate, Sendable {
    let queue = DispatchQueue(label: "Shot.voiceover.levels")
    private let state = OSAllocatedUnfairLock(initialState: (listening: false, live: LiveWaveform()))

    var waveform: Waveform { state.withLock { $0.live.waveform } }

    func listen() {
        state.withLock { $0 = (true, LiveWaveform()) }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard state.withLock({ $0.listening }), let samples = AudioMeter.monoSamples(of: sampleBuffer) else {
            return
        }
        state.withLock { $0.live.add(samples.values, sampleRate: samples.sampleRate) }
    }
}
