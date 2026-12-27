import AppKit
import AVFoundation
import Observation
import os
import ShotCore
import UniformTypeIdentifiers

private let log = Logger.shot("video-editor")

enum VideoEditorButton {
    case save, export
}

@MainActor
@Observable
final class VideoEditorModel {
    let fileURL: URL
    let confirmations = ActionConfirmations<VideoEditorButton>()
    private(set) var version: URL?
    let player = AVPlayer()
    private let seeker: PlayerSeeker
    private(set) var duration: Double = 0
    private(set) var aspectRatio: CGFloat = 16 / 9
    private(set) var project: Project {
        didSet {
            if dragOrigin == nil {
                fitDuration = max(fitDuration, project.duration)
            }
            projectDidChange()
        }
    }
    private(set) var fitDuration: Double = 0
    private(set) var selection: Range<Double>?
    private(set) var pausePreview: PausePreview?
    private(set) var isFindingPauses = false
    private(set) var currentTime: Double = 0
    private(set) var itemIsComposite = false
    private(set) var isPlaying = false
    private(set) var voiceover: VoiceoverPhase = .idle
    @ObservationIgnored private var voiceoverRecorder: VoiceoverRecorder?
    private var voiceoverTask: Task<Void, Never>?
    private(set) var liveTake: LiveTake? {
        didSet {
            if (oldValue == nil) != (liveTake == nil) {
                Task { @MainActor [weak self] in self?.onLayoutChanged?() }
            }
        }
    }

    var isVoiceoverBusy: Bool { voiceover.isActive || liveTake != nil }
    var isFinishingVoiceover: Bool { voiceover == .idle && liveTake != nil }
    @ObservationIgnored private var lastTakeFailed = false
    var captions: CaptionPhase = .idle
    @ObservationIgnored var captionTask: Task<Void, Never>?
    @ObservationIgnored private var finishedWaveform: Waveform?

    struct LiveTake: Equatable {
        let url: URL
        let id: UUID
        var start: Double
        var stoppedAt: Double?

        func recordedEnd(playhead: Double) -> Double { max(start, stoppedAt ?? playhead) }
    }

    var timelineProject: Project {
        guard let liveTake else {
            return project
        }
        let start = voiceover == .idle || voiceover.isRecording ? liveTake.start : playhead
        return project.showingLiveTake(from: start, to: liveTake.recordedEnd(playhead: playhead))
    }

    var liveWaveform: Waveform {
        voiceoverRecorder?.liveWaveform ?? finishedWaveform ?? Waveform(peaks: [], duration: 0)
    }
    var isExporting: Bool { exportTask != nil }
    private var exportTask: Task<Bool, Never>?
    private(set) var thumbnailSets: [URL: [CGImage?]] = [:]
    @ObservationIgnored private var thumbnailSources: [URL: ThumbnailSource] = [:]
    @ObservationIgnored private var failedWaveforms: Set<URL> = []
    private(set) var options = Preferences().videoExportOptions
    private(set) var estimatedSize: Int?
    private(set) var estimateFailed = false
    @ObservationIgnored private var estimatedPlan: VideoExportPlan?
    private(set) var sidePanel: VideoSidePanel?
    private(set) var exportFraction: Double?
    private(set) var lastExport: URL?
    @ObservationIgnored private var showsExportToast = false
    private(set) var clicks: RecordedClicks?
    private(set) var history = VideoEditHistory()
    private var savedProject: Project?
    @ObservationIgnored private var restoring: Project?

    private(set) var zoom: Double = 1
    private(set) var snapping = true
    private(set) var selectedClipID: UUID? {
        didSet {
            if selectedClipID != oldValue {
                selectedKeyframe = nil
            }
        }
    }
    private(set) var selectedKeyframe: Double?
    private(set) var waveforms: [URL: Waveform] = [:]
    private(set) var annotationTool: EditorTool?
    private(set) var toolAfterCrop: EditorTool?
    private(set) var cropTarget: VideoCropTarget?
    var cropDraft: CGRect?
    @ObservationIgnored var cropViewTransform: CGAffineTransform = .identity
    var cropBarClearance: CGFloat = 0
    var cropAspect: CropAspect = CropAspect(rawValue: UserDefaults.standard.string(forKey: PreferenceKey.editorCropAspect) ?? "") ?? .free {
        didSet { UserDefaults.standard.set(cropAspect.rawValue, forKey: PreferenceKey.editorCropAspect) }
    }
    var annotationStyle = Preferences().editorStyle
    var showsStickerPicker = false
    @ObservationIgnored @Setting(PreferenceKey.editorRecentStickers) private var storedRecentStickers: String
    var editingText: Annotation?
    @ObservationIgnored var editingClipID: UUID?
    var editingSelection: Range<Int>?
    @ObservationIgnored var commitPendingText: (() -> Void)?
    @ObservationIgnored var editStickerTextInCanvas: ((UUID) -> Bool)?
    @ObservationIgnored var onLayoutChanged: (() -> Void)?
    var stylePreview: ObjectStyle? {
        didSet {
            if stylePreview != oldValue {
                previewStyle()
            }
        }
    }
    @ObservationIgnored private var styledPreviewClip: UUID?
    private(set) var lastBorderColor: RGBA?

    @ObservationIgnored private var dragOrigin: Project?
    @ObservationIgnored private var pendingEdgePreview: EdgePreview?
    @ObservationIgnored private var edgePreview: EdgePreview?
    private static let edgePreviewStopSlack = 1.0 / 30
    private(set) var laneDrop: LaneDropPreview?
    @ObservationIgnored private var rebuildTask: Task<Void, Never>?
    @ObservationIgnored private var importTask: Task<Void, Never>?
    @ObservationIgnored private var liveState: (hidden: Set<UUID>, drawn: [AnnotationClip]) = ([], [])
    @ObservationIgnored private var compositeLive: LiveAnnotations?
    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var cutObserver: Any?
    @ObservationIgnored private var statusObservation: NSKeyValueObservation?

    init(fileURL: URL, restoring: Project? = nil, version: URL? = nil) {
        self.fileURL = fileURL
        seeker = PlayerSeeker(player)
        self.restoring = restoring
        self.version = restoring == nil ? nil : version
        project = Project(source: fileURL, duration: 0, canvasSize: .zero, hasAudio: false)
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 60), queue: .main) { [weak self] time in
            MainActor.assumeIsolated {
                self?.currentTime = time.seconds
                self?.endEdgePreview(reaching: time.seconds)
            }
        }
        statusObservation = player.observe(\.timeControlStatus) { [weak self] player, _ in
            let playing = player.timeControlStatus != .paused
            let reason = "playback stopped at item status \(player.currentItem?.status.rawValue ?? -1), \(player.currentItem?.error?.localizedDescription ?? "no error")"
            Task { @MainActor in
                self?.isPlaying = playing
                if !playing {
                    self?.voiceoverPlaybackPaused(because: reason)
                }
            }
        }
    }

    private var trim: TrimEdit? { project.trimEdit }

    var range: TrimRange { trim?.range ?? TrimRange(duration: duration) }

    var cuts: CutList { trim?.cuts ?? CutList() }

    var isComposite: Bool { project.trimEdit == nil }

    var playhead: Double { itemIsComposite ? currentTime : project.timelinePosition(ofSource: currentTime) }

    var selectedClip: Clip? { selectedClipID.flatMap(project.clip) }

    var isDirty: Bool { isComposite || !range.isFull(duration: duration) || !cuts.isEmpty }

    var hasUnsavedChanges: Bool { isFinishingVoiceover || (isDirty && project != savedProject) }

    var tracksExtraHeight: CGFloat {
        TracksView.extraHeight(for: timelineProject)
    }

    var edit: VideoEdit { VideoEdit(project: project, options: options) }

    var keptLength: Double { project.duration }

    func load() async throws {
        let asset = AVURLAsset(url: fileURL)
        do {
            let duration = try await asset.load(.duration).seconds
            guard duration > 0 else {
                throw LoadFailure(reason: String(localized: "it has no length"))
            }
            guard let track = try await asset.loadTracks(withMediaType: .video).first else {
                throw LoadFailure(reason: String(localized: "it has no video track"))
            }
            let (naturalSize, transform) = try await track.load(.naturalSize, .preferredTransform)
            let size = naturalSize.applying(transform)
            let hasAudio = try await !asset.loadTracks(withMediaType: .audio).isEmpty
            self.duration = duration
            aspectRatio = size.height == 0 ? 16 / 9 : abs(size.width / size.height)
            project = restoring ?? Project(source: fileURL, duration: duration, canvasSize: CGSize(width: abs(size.width), height: abs(size.height)), hasAudio: hasAudio)
            restoring = nil
            savedProject = project
            clicks = RecordedClicks.read(for: fileURL)
        } catch let failure as LoadFailure {
            throw failure
        } catch {
            log.error("Could not load video: \(error.localizedDescription, privacy: .public)")
            throw LoadFailure(reason: String(localized: "it isn't a video Shot can read"))
        }
        rebuildTask?.cancel()
        itemIsComposite = false
        player.replaceCurrentItem(with: AVPlayerItem(asset: asset))
        fitDuration = project.duration
        selection = nil
        selectedClipID = nil
        history.reset()
        currentTime = 0
        thumbnailSets = [:]
        thumbnailSources = [:]
        waveforms = [:]
        refreshPlayer()
    }

    struct LoadFailure: LocalizedError {
        let reason: String
        var errorDescription: String? { reason }
    }

    func teardown() {
        cancelVoiceover()
        cancelCaptions()
        rebuildTask?.cancel()
        importTask?.cancel()
        player.pause()
        for observer in [timeObserver, cutObserver].compactMap(\.self) {
            player.removeTimeObserver(observer)
        }
        timeObserver = nil
        cutObserver = nil
        statusObservation = nil
    }

    func beginDrag() {
        dragOrigin = project
        player.pause()
    }

    func drag(_ handle: TrimHandle, to time: Double) {
        if let moved = dragOrigin?.trimmingMain(handle, toSource: time) {
            project = moved
        }
        guard !itemIsComposite else {
            seekTimeline(to: handle == .start ? 0 : project.duration)
            return
        }
        seek(to: handle == .start ? range.start : range.end)
    }

    func endDrag() {
        let origin = dragOrigin
        dragOrigin = nil
        let landed = laneDrop?.result
        if let landed {
            project = landed
        }
        laneDrop = nil
        guard let origin, origin != project else {
            return
        }
        history.record(VideoEdit(project: origin, options: options))
        if landed == nil {
            fitDuration = max(fitDuration, project.duration)
            projectDidChange()
        }
    }

    func moveClip(_ id: UUID, toStart time: Double, snapThreshold threshold: Double, drop: LaneDrop? = nil) {
        guard let origin = dragOrigin else {
            return
        }
        let snap = snapping ? threshold : nil
        if let drop, let moved = origin.moving(clip: id, toStart: time, onto: drop, snapWithin: snap, snapTo: [playhead]),
           let landed = moved.annotationClip(id).map({ $0.start..<$0.end }) ?? moved.clip(id).map({ $0.start..<$0.end }),
           moved.trackID(of: id) != origin.trackID(of: id) {
            project = origin
            laneDrop = LaneDropPreview(clip: id, range: landed, drop: drop, result: moved)
            return
        }
        laneDrop = nil
        if let moved = origin.moving(clip: id, toStart: time, snapWithin: snap, snapTo: [playhead]) {
            project = moved
        }
    }

    func trimClip(_ id: UUID, _ edge: TrimHandle, toTimeline time: Double, snapThreshold threshold: Double) {
        let snap = snapping ? threshold : nil
        if let trimmed = dragOrigin?.trimming(clip: id, edge, toTimeline: time, snapWithin: snap, snapTo: [playhead]) {
            project = trimmed
        }
    }

    func toggleDrawing() {
        if toolAfterCrop != nil {
            toolAfterCrop = nil
            applyCrop()
            return
        }
        guard !isAnnotating else {
            setAnnotationTool(nil)
            return
        }
        setAnnotationTool(annotationStyle.tool == .crop || annotationStyle.tool == .hand ? .arrow : annotationStyle.tool)
    }

    func toggleSnapping() {
        snapping.toggle()
    }

    func zoom(bySteps steps: Int) {
        zoom = TimelineZoom.zoomed(zoom, bySteps: steps)
    }

    func resetZoom() {
        zoom = 1
    }

    func setZoom(_ new: Double) {
        zoom = min(max(new, TimelineZoom.range.lowerBound), TimelineZoom.range.upperBound)
    }

    func selectClip(_ id: UUID?) {
        if id != selectedClipID, cropTarget != nil {
            cancelCrop()
        }
        selectedClipID = id
    }

    @ObservationIgnored private var keyboardLane = 0

    private var currentLane: Int {
        if let id = selectedClipID, let track = project.trackID(of: id), let index = project.tracks.firstIndex(where: { $0.id == track }) {
            return index
        }
        return project.tracks.indices.contains(keyboardLane) ? keyboardLane : 0
    }

    func selectAdjacentClip(forward: Bool) -> Bool {
        let lane = currentLane
        guard let target = TimelineNavigation.step(forward: forward, onTrack: lane, in: project, selected: selectedClipID, playhead: playhead) else {
            return false
        }
        keyboardLane = lane
        selectClip(target.id)
        seekTimeline(to: target.start)
        return true
    }

    func moveToAdjacentLane(down: Bool) -> Bool {
        guard let lane = TimelineNavigation.lane(down: down, from: currentLane, in: project) else {
            return false
        }
        keyboardLane = lane
        selectClip(TimelineNavigation.item(onTrack: lane, at: playhead, in: project)?.id)
        return true
    }

    func markRange(start: Bool) {
        selection = TimelineNavigation.marking(start, at: playhead, current: selection, duration: project.duration)
    }

    func selectClip(at time: Double?) {
        selectedClipID = time.flatMap { project.mainClip(at: $0)?.id }
    }

    func scrub(toTimeline time: Double, snapThreshold threshold: Double) {
        var target = min(max(time, 0), project.duration)
        if snapping, let snapped = Snapping.snap(target, to: project.snapPoints(), within: threshold) {
            target = snapped
        }
        seekTimeline(to: target)
    }

    @discardableResult
    func split(at time: Double? = nil) -> Bool {
        guard !isExporting, let split = project.splitting(at: time ?? playhead) else {
            return false
        }
        replaceProject(with: split)
        return true
    }

    func toggle(_ flag: WritableKeyPath<Track, Bool>, ofTrack index: Int) {
        guard !isExporting, project.tracks.indices.contains(index) else {
            return
        }
        var changed = project
        changed.tracks[index][keyPath: flag].toggle()
        replaceProject(with: changed)
    }

    func setVoiceoverDrop(_ drop: Double) {
        guard !isExporting else {
            return
        }
        var changed = dragOrigin ?? project
        changed.voiceoverDrop = drop
        replaceProject(with: changed, coalescing: "voiceoverDrop")
    }

    func moveSelectedClip(_ move: LayerMove) -> Bool {
        guard let id = selectedClipID, let track = project.tracks.firstIndex(where: { $0.id == project.trackID(of: id) }), project.stackedTrackIndices.contains(track) else {
            return false
        }
        if !isExporting, let moved = project.moving(clip: id, move) {
            replaceProject(with: moved)
        }
        return true
    }

    func deleteTrack(_ index: Int) {
        guard !isExporting, project.tracks.indices.contains(index), project.tracks[index].kind == .overlay else {
            return
        }
        if let id = selectedClipID, project.tracks[index].annotations.contains(where: { $0.id == id }) {
            selectedClipID = nil
        }
        replaceProject(with: project.deletingOverlays([project.tracks[index].id]))
    }

    func deleteSelectedClip() -> Bool {
        guard let id = selectedClipID, !isExporting else {
            return false
        }
        selectedClipID = nil
        guard let cut = project.deleting(clip: id) else {
            Toast.error(project.clip(id).map { _ in String(localized: "Can't delete this clip") } ?? String(localized: "Can't cut all of the video"))
            return true
        }
        let joinedAt = project.main.clips.first { $0.id == id }?.start ?? playhead
        replaceProject(with: cut)
        seekTimeline(to: min(joinedAt, project.duration))
        return true
    }

    func addDropped(_ urls: [URL]) {
        let gifs = urls.filter { $0.isFileURL && UTType(filenameExtension: $0.pathExtension)?.conforms(to: .gif) == true }
        for url in gifs where !isExporting {
            addImage(from: url)
        }
        let others = urls.filter { !gifs.contains($0) }
        if !others.isEmpty {
            importMedia(others)
        }
    }

    func importMedia(_ urls: [URL], appendToMain: Bool = false) {
        guard !isExporting else {
            return
        }
        let previous = importTask
        importTask = Task {
            await previous?.value
            var media: [(url: URL, media: ImportedMedia)] = []
            for url in urls {
                do {
                    media.append((url, try await MediaProbe.probe(url)))
                } catch {
                    Toast.error(error.localizedDescription)
                }
            }
            guard !Task.isCancelled else {
                return
            }
            var changed = project
            var added: UUID?
            for (url, media) in media {
                guard let result = appendToMain ? changed.appending(media) : changed.importing(media, at: playhead) else {
                    Toast.error("Can't add \(url.lastPathComponent) there")
                    continue
                }
                changed = result.project
                added = result.clip
            }
            guard let added else {
                return
            }
            replaceProject(with: changed)
            selectedClipID = added
            log.notice("Imported \(urls.count, privacy: .public) files")
        }
    }

    func loadWaveform(for source: URL) async {
        guard waveforms[source] == nil else {
            return
        }
        do {
            waveforms[source] = try await Waveform.load(source)
        } catch {
            if failedWaveforms.insert(source).inserted {
                log.error("Waveform of \(source.lastPathComponent, privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    func select(fromSource anchor: Double, toSource time: Double) {
        let ends = [anchor, time].map { TimelineSelection.clamped($0, to: duration) }
        select(fromTimeline: project.timelinePosition(ofSource: ends[0]), toTimeline: project.timelinePosition(ofSource: ends[1]))
        seek(to: ends[1])
    }

    func select(fromTimeline anchor: Double, toTimeline time: Double) {
        player.pause()
        let marked = TimelineSelection.range(from: anchor, to: time, duration: project.duration)
        selection = marked.range
        seekTimeline(to: marked.shownTime)
    }

    @discardableResult
    func clearSelection() -> Bool {
        defer { selection = nil }
        return selection != nil
    }

    var canCutPauses: Bool { !project.main.clips.isEmpty && !isExporting && !isFindingPauses }

    func findPauses() async {
        guard canCutPauses else {
            return
        }
        isFindingPauses = true
        defer { isFindingPauses = false }
        let before = project
        let sources = Set(before.tracks.filter { $0.kind == .audio && !$0.isMuted }.flatMap(\.clips).map(\.source))
        for source in sources {
            await loadWaveform(for: source)
        }
        guard project == before else {
            return
        }
        let peaks = waveforms.filter { sources.contains($0.key) }.mapValues(\.peaks)
        guard !peaks.isEmpty else {
            Toast.show("There's no sound to find pauses in")
            return
        }
        let pauses = before.speechPauses(peaks: peaks)
        guard !pauses.isEmpty else {
            Toast.show("No pauses longer than a second")
            return
        }
        player.pause()
        selection = nil
        pausePreview = PausePreview(pauses: pauses)
    }

    var selectionSpeed: Double? { selection.flatMap { project.speed(over: $0) } }

    func setSelectionSpeed(_ speed: Double) {
        guard let selection, !isExporting else {
            return
        }
        guard let changed = project.setting(speed: speed, over: selection) else {
            Toast.error("Can't change the speed there")
            return
        }
        if replaceProject(with: changed.project) {
            self.selection = changed.range
        }
    }

    func togglePause(_ index: Int) {
        pausePreview = pausePreview?.toggling(index)
    }

    @discardableResult
    func cancelPauses() -> Bool {
        defer { pausePreview = nil }
        return pausePreview != nil
    }

    func cutPauses() {
        guard let preview = pausePreview, !preview.cuts.isEmpty, !isExporting else {
            return
        }
        guard let cut = project.removing(gaps: preview.cuts) else {
            pausePreview = nil
            Toast.error("Can't cut all of the video")
            return
        }
        let saved = preview.savedLength
        if replaceProject(with: cut) {
            Toast.show("Cut \(Timecode.string(saved)) of pauses")
        }
    }

    func cutSelection() -> Bool {
        guard let selection, !isExporting else {
            return false
        }
        self.selection = nil
        guard let cut = project.removing(gaps: [selection]) else {
            Toast.error("Can't cut all of the video")
            return true
        }
        replaceProject(with: cut)
        return true
    }

    var canTrimIdleTime: Bool { !project.main.clips.isEmpty && !isExporting && !isFindingIdleTime }
    private(set) var isFindingIdleTime = false

    func trimIdleTime() async {
        guard canTrimIdleTime, let first = project.main.clips.first, let last = project.main.clips.last else {
            return
        }
        isFindingIdleTime = true
        defer { isFindingIdleTime = false }
        let before = project
        var sources = [first.source: first.sourceDuration]
        sources[last.source] = last.sourceDuration
        var found: [URL: TrimRange] = [:]
        for (source, length) in sources {
            await loadWaveform(for: source)
            let peaks = waveforms[source]?.peaks ?? []
            do {
                found[source] = try await Task.detached(priority: .userInitiated) {
                    let sampled = try await KeyFrameExtractor.differences(in: source, duration: length)
                    return IdleTrim.range(differences: sampled.differences, times: sampled.actual, audio: peaks, duration: length)
                }.value
            } catch {
                log.error("Trim Idle Time failed: \(error.localizedDescription, privacy: .public)")
                Toast.error("Couldn't read the video")
                return
            }
        }
        guard project == before else {
            return
        }
        guard found[first.source] != nil || found[last.source] != nil else {
            Toast.show("Couldn't find any movement or speech to trim around")
            return
        }
        let trimmed: Project
        if let trim {
            guard let range = found[trim.source], let tighter = IdleTrim.tightening(self.range, to: range) else {
                Toast.show("No idle time to trim")
                return
            }
            guard let tightened = project.trimmingMain(to: tighter) else {
                Toast.error("Can't trim the video there")
                return
            }
            trimmed = tightened
        } else {
            let ends = project.idleEnds(firstClipKeeps: found[first.source], lastClipKeeps: found[last.source])
            guard let rippled = project.trimmingIdle(ends) else {
                Toast.show("No idle time to trim")
                return
            }
            trimmed = rippled
        }
        guard replaceProject(with: trimmed) else {
            return
        }
        seekTimeline(to: 0)
        Toast.show("Trimmed \(Timecode.string(before.duration - trimmed.duration)) of idle time")
    }

    func setOptions(_ new: VideoExportOptions) {
        guard new != options else {
            return
        }
        history.record(edit)
        options = new
        Preferences.remember(options)
    }

    func undo() {
        history.stopCoalescing()
        endCropForUndo()
        if !isExporting, !voiceover.isActive, let previous = history.undo(from: edit) {
            restore(previous)
        }
    }

    func redo() {
        history.stopCoalescing()
        endCropForUndo()
        if !isExporting, !voiceover.isActive, let next = history.redo(from: edit) {
            restore(next)
        }
    }

    private func restore(_ edit: VideoEdit) {
        project = edit.project
        selection = nil
        let kept = project.keepingSelection(clip: selectedClipID, keyframe: selectedKeyframe)
        if selectedClipID != kept.clip {
            selectedClipID = kept.clip
        }
        if selectedKeyframe != kept.keyframe {
            selectedKeyframe = kept.keyframe
        }
        if options != edit.options {
            options = edit.options
            Preferences.remember(options)
        }
    }

    private func projectDidChange() {
        pausePreview = nil
        guard dragOrigin == nil else {
            return
        }
        onLayoutChanged?()
        refreshPlayer()
    }

    private func refreshPlayer() {
        guard dragOrigin == nil else {
            return
        }
        if shownProject.trimEdit == nil || isAnnotating {
            rebuildComposite()
        } else if itemIsComposite {
            reloadRecording()
        } else {
            applyRange()
        }
    }

    private func rebuildComposite() {
        rebuildTask?.cancel()
        let snapshot = shownProject
        rebuildTask = Task {
            try? await Task.sleep(for: VideoEditorPacing.compositeRebuildSettle)
            guard !Task.isCancelled else {
                return
            }
            do {
                let built = try await CompositionBuilder.build(snapshot)
                guard !Task.isCancelled else {
                    return
                }
                let resume = playhead
                let item = AVPlayerItem(asset: built.asset)
                item.audioTimePitchAlgorithm = .spectral
                item.videoComposition = built.videoComposition
                item.audioMix = built.audioMix
                player.pause()
                removeCutObserver()
                itemIsComposite = true
                player.replaceCurrentItem(with: item)
                seekTimeline(to: min(resume, built.duration))
                liveState = ([], [])
                compositeLive = built.live
                playPendingEdgePreview()
            } catch {
                log.error("Could not build the composite: \(error.localizedDescription, privacy: .public)")
                Toast.error("Couldn't show the edit: \(error.localizedDescription)")
            }
        }
    }

    private func reloadRecording() {
        rebuildTask?.cancel()
        let resume = playhead
        player.pause()
        itemIsComposite = false
        player.replaceCurrentItem(with: AVPlayerItem(url: fileURL))
        applyRange()
        seekTimeline(to: resume)
    }

    private func removeCutObserver() {
        if let cutObserver {
            player.removeTimeObserver(cutObserver)
        }
        cutObserver = nil
    }

    private func applyRange() {
        guard !itemIsComposite else {
            return
        }
        player.currentItem?.forwardPlaybackEndTime = CMTime(seconds: cuts.playbackEnd(in: range), preferredTimescale: VideoTimescale.standard)
        if let cutObserver {
            player.removeTimeObserver(cutObserver)
        }
        cutObserver = nil
        let starts = cuts.skipPoints(in: range)
        guard !starts.isEmpty else {
            return
        }
        cutObserver = player.addBoundaryTimeObserver(forTimes: starts.map { NSValue(time: CMTime(seconds: $0, preferredTimescale: VideoTimescale.standard)) }, queue: .main) { [weak self] in
            MainActor.assumeIsolated {
                self?.skipCut()
            }
        }
    }

    private func skipCut() {
        if let cut = cuts.cut(reachedAt: player.currentTime().seconds) {
            seek(to: cut.upperBound)
        }
    }

    func togglePlay() {
        if voiceover.isActive {
            toggleVoiceover()
            return
        }
        edgePreview = nil
        if isPlaying {
            player.pause()
            return
        }
        if itemIsComposite {
            if playhead >= project.duration - 0.02 {
                seek(to: 0)
            }
        } else {
            let start = cuts.playbackStart(from: currentTime, in: range)
            if start != currentTime {
                seek(to: start)
            }
        }
        player.play()
    }

    var canRecordVoiceover: Bool {
        !isExporting && !captions.isWorking && voiceoverTask == nil && project.duration - playhead >= VoiceoverPhase.shortestTake
    }

    func toggleVoiceover() {
        switch voiceover {
        case .idle: startVoiceover()
        case .countingDown: cancelVoiceover()
        case .recording: finishVoiceover(because: "stop pressed")
        }
    }

    private func startVoiceover() {
        guard !isExporting, !captions.isWorking, voiceoverTask == nil else {
            return
        }
        guard project.duration - playhead >= VoiceoverPhase.shortestTake else {
            Toast.error(String(localized: "Move the playhead back to record a voiceover"))
            return
        }
        player.pause()
        endCropForUndo()
        selection = nil
        let recorder = VoiceoverRecorder()
        voiceoverRecorder = recorder
        let take = LiveTake(url: VoiceoverRecorder.newFile(), id: UUID(), start: playhead)
        finishedWaveform = nil
        liveTake = take
        voiceover = .countingDown(VoiceoverPhase.countdownSeconds)
        voiceoverTask = Task {
            defer { voiceoverTask = nil }
            let deviceID = Preferences().microphoneDeviceID
            async let prepared: Error? = {
                do {
                    try await recorder.prepare(deviceID: deviceID)
                    return nil
                } catch {
                    return error
                }
            }()
            for remaining in stride(from: VoiceoverPhase.countdownSeconds, to: 0, by: -1) {
                voiceover = .countingDown(remaining)
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled {
                    break
                }
            }
            let failure = await prepared
            await rebuildTask?.value
            guard !Task.isCancelled, voiceoverRecorder === recorder else {
                recorder.cancel()
                return
            }
            if let failure {
                abandonVoiceover(recorder, failure)
                return
            }
            do {
                try await recorder.start(to: take.url)
            } catch {
                abandonVoiceover(recorder, error)
                return
            }
            guard voiceoverRecorder === recorder else {
                recorder.cancel()
                return
            }
            player.isMuted = true
            liveTake?.start = playhead
            voiceover = .recording(from: playhead)
            player.play()
            log.notice("Voiceover started at \(self.playhead, privacy: .public)")
        }
    }

    private func abandonVoiceover(_ recorder: VoiceoverRecorder, _ error: Error) {
        recorder.cancel()
        clearLiveTake()
        voiceoverRecorder = nil
        voiceover = .idle
        player.isMuted = false
        log.error("Voiceover couldn't start: \(error.localizedDescription, privacy: .public)")
        Toast.error(error.localizedDescription)
    }

    private func clearLiveTake() {
        liveTake = nil
        finishedWaveform = nil
    }

    func cancelVoiceover() {
        clearLiveTake()
        voiceoverTask?.cancel()
        voiceoverRecorder?.cancel()
        voiceoverRecorder = nil
        voiceover = .idle
        player.isMuted = false
    }

    private func voiceoverPlaybackPaused(because reason: String) {
        guard voiceover.isRecording else {
            return
        }
        let canPlay = player.currentItem?.status == .readyToPlay
        guard VoiceoverPhase.pauseEndsTake(playhead: playhead, duration: project.duration, canPlay: canPlay) else {
            log.notice("Voiceover playback paused without a stop, resuming: \(reason, privacy: .public)")
            player.play()
            return
        }
        finishVoiceover(because: reason)
    }

    private(set) var isCleaningVoiceover = false

    private func finishVoiceover(because reason: String) {
        guard case .recording(let start) = voiceover, let recorder = voiceoverRecorder, let take = liveTake else {
            return
        }
        log.notice("Voiceover stopping at \(self.playhead, privacy: .public): \(reason, privacy: .public)")
        finishedWaveform = recorder.liveWaveform
        liveTake?.stoppedAt = playhead
        let trimmed = ContinuousClock.now + .milliseconds(320)
        lastTakeFailed = false
        voiceoverRecorder = nil
        voiceover = .idle
        player.pause()
        player.isMuted = false
        voiceoverTask = Task {
            defer {
                voiceoverTask = nil
                clearLiveTake()
            }
            guard let finished = await recorder.finish() else {
                return
            }
            do {
                if let error = finished.error {
                    throw error
                }
                if Preferences().isolateVoiceover {
                    await isolateVoice(in: finished.url)
                }
                let media = try await MediaProbe.probe(finished.url)
                guard let added = project.addingVoiceover(source: finished.url, duration: media.duration, at: start, id: take.id) else {
                    try? FileManager.default.removeItem(at: finished.url)
                    log.notice("Voiceover take too short to keep")
                    return
                }
                try? await Task.sleep(until: trimmed)
                waveforms[take.url] = finishedWaveform
                replaceProject(with: added.project)
                selectedClipID = added.clip
                clearLiveTake()
                if let loaded = try? await Waveform.load(take.url) {
                    waveforms[take.url] = loaded
                }
                log.notice("Voiceover take of \(media.duration, privacy: .public)s added at \(start, privacy: .public)")
            } catch {
                lastTakeFailed = true
                try? FileManager.default.removeItem(at: finished.url)
                log.error("Voiceover take failed: \(error.localizedDescription, privacy: .public)")
                Toast.error(String(localized: "Couldn't keep the voiceover: \(error.localizedDescription)"))
            }
        }
    }

    func finishedVoiceover() async -> Bool {
        guard isFinishingVoiceover, let voiceoverTask else {
            return true
        }
        Toast.show("Finishing your voiceover first…", duration: .seconds(3))
        await voiceoverTask.value
        return !lastTakeFailed
    }

    private func isolateVoice(in url: URL) async {
        isCleaningVoiceover = true
        defer { isCleaningVoiceover = false }
        do {
            try await VoiceIsolation.clean(url)
            log.notice("Voiceover cleaned up with voice isolation")
        } catch {
            log.error("Voice isolation failed: \(error.localizedDescription, privacy: .public)")
            Toast.error("Kept your voiceover as recorded, since its noise couldn’t be cleaned up")
        }
    }

    func step(_ frames: Int) {
        player.pause()
        player.currentItem?.step(byCount: frames)
    }

    func seek(to time: Double) {
        currentTime = time
        seeker.seek(to: CMTime(seconds: time, preferredTimescale: VideoTimescale.standard))
    }

    func seekTimeline(to time: Double) {
        edgePreview = nil
        seek(to: itemIsComposite ? time : project.sourceTime(atTimeline: time))
    }

    func nudgePlayhead(bySeconds seconds: Double) {
        seekTimeline(to: min(max(0, playhead + seconds), keptLength))
    }

    func loadThumbnails(of source: URL, duration: Double, aspectRatio: CGFloat, count: Int, height: CGFloat) async {
        let times = TrimTimeline(duration: duration, minX: 0, width: 0).thumbnailTimes(count: count)
        let size = CGSize(width: height * aspectRatio * 2, height: height * 2)
        if thumbnailSources[source]?.generator.maximumSize != size {
            thumbnailSources[source] = ThumbnailSource(url: source, maximumSize: size)
        }
        guard let fetcher = thumbnailSources[source] else {
            return
        }
        let cached = fetcher.cache.frames(for: times, spacing: duration / Double(times.count))
        let old = thumbnailSets[source] ?? []
        var frames = times.indices.map { cached[$0] ?? (old.isEmpty ? nil : old[min(old.count - 1, $0 * old.count / times.count)]) }
        thumbnailSets[source] = frames
        let missing = times.indices.filter { cached[$0] == nil }
        guard !missing.isEmpty else {
            return
        }
        let requested = missing.map { CMTime(seconds: times[$0], preferredTimescale: VideoTimescale.standard) }
        var lastWrite = ContinuousClock.now
        var unwritten = false
        for await result in fetcher.generator.images(for: requested) {
            guard !Task.isCancelled, thumbnailSets[source]?.count == frames.count else {
                return
            }
            guard let position = requested.firstIndex(of: result.requestedTime), let image = try? result.image else {
                continue
            }
            let index = missing[position]
            fetcher.cache.insert(image, at: times[index])
            frames[index] = image
            unwritten = true
            if ContinuousClock.now - lastWrite > VideoEditorPacing.thumbnailPublishInterval {
                thumbnailSets[source] = frames
                lastWrite = .now
                unwritten = false
            }
        }
        if unwritten, !Task.isCancelled, thumbnailSets[source]?.count == frames.count {
            thumbnailSets[source] = frames
        }
    }

    func copy() async {
        guard await finishedVoiceover() else {
            return
        }
        guard isDirty else {
            Clipboard.copy(fileURL: fileURL)
            Toast.done("Copied")
            return
        }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Shot/\(UUID().uuidString)")
        let output = folder.appendingPathComponent(fileURL.lastPathComponent)
        guard await export(to: output, creating: folder, keepingProject: false) else {
            try? FileManager.default.removeItem(at: folder)
            return
        }
        Clipboard.copy(fileURL: output)
        Toast.done("Copied")
    }

    @discardableResult
    func save() async -> Bool {
        guard await finishedVoiceover() else {
            return false
        }
        guard isDirty else {
            Toast.error("Nothing to save yet")
            return false
        }
        if isComposite {
            return await saveCopy()
        }
        let edited = project
        let replacements: URL
        do {
            replacements = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: fileURL, create: true)
        } catch {
            Toast.error("Couldn't save: \(error.localizedDescription)")
            return false
        }
        defer { try? FileManager.default.removeItem(at: replacements) }
        let trimmed = replacements.appendingPathComponent(fileURL.lastPathComponent)
        guard await export(to: trimmed, creating: nil, keepingProject: false) else {
            return false
        }
        var trashed: NSURL?
        do {
            let original = replacements.appendingPathComponent("original").appendingPathComponent(fileURL.lastPathComponent)
            try FileManager.default.createDirectory(at: original.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: fileURL, to: original)
            try FileManager.default.trashItem(at: original, resultingItemURL: &trashed)
            _ = try FileManager.default.replaceItemAt(fileURL, withItemAt: trimmed)
        } catch {
            Toast.error("Couldn't save: \(error.localizedDescription)")
            return false
        }
        keepClicks(through: edited)
        version = nil
        log.notice("Saved edited video: \(self.fileURL.path)")
        Clipboard.copy(fileURL: fileURL)
        confirmations.show("Saved", on: .save)
        Toast.show("Saved and copied. The original recording is in the Trash.\(TemporaryCaptures.toastNote(for: fileURL))",
                   duration: .seconds(5), reveal: trashed as URL?)
        do {
            try await load()
        } catch {
            log.error("Reloading the saved video failed: \(error.localizedDescription, privacy: .public)")
            Toast.error("Saved, but couldn't reload it: \(error.localizedDescription)")
        }
        return true
    }

    private func saveCopy() async -> Bool {
        guard !isExporting else {
            return false
        }
        let output = VersionWriter.videoCopyURL(of: fileURL, prefix: Preferences().filePrefix)
        guard await export(to: output, creating: nil, keepingProject: true) else {
            try? FileManager.default.removeItem(at: output)
            return false
        }
        log.notice("Saved a copy of the edited video: \(output.path)")
        Clipboard.copy(fileURL: output)
        Toast.dismiss()
        confirmations.show("Saved", on: .save)
        return true
    }

    func export() async {
        guard await finishedVoiceover(), !isExporting, !holdsExportForCaptions() else {
            return
        }
        let options = options, project = project, plan = VideoExportPlan(project: project, options: options), fileURL = fileURL
        let output = FileNaming.uniqueURL(in: fileURL.deletingLastPathComponent(), date: Date(), pathExtension: options.format.fileExtension, prefix: Preferences().filePrefix)
        var truncated = false
        lastExport = nil
        let exported = await exporting { progress in
            let outcome = try await VersionWriter.writeVideo(plan, of: project, original: fileURL, to: output, projects: .app, progress: progress)
            truncated = outcome.truncated
            log.notice("Exported \(plan.kind.rawValue, privacy: .public) at \(options.speed, privacy: .public)×, muted \(options.muted, privacy: .public), passthrough \(outcome.passthrough, privacy: .public), \(outcome.frameCount ?? 0, privacy: .public) GIF frames")
        }
        guard exported else {
            try? FileManager.default.removeItem(at: output)
            return
        }
        wrote(project, to: output)
        Clipboard.copy(fileURL: output)
        lastExport = output
        confirmations.show("Exported", on: .export)
        if truncated {
            Toast.show("Exported and copied \(output.lastPathComponent) (first \(Int(GIFExporter.maxDuration)) s only)", duration: .seconds(3))
        } else {
            Toast.dismiss()
        }
    }

    func refreshEstimate() async {
        let plan = VideoExportPlan(project: project, options: options)
        if plan == estimatedPlan, estimatedSize != nil || estimateFailed {
            return
        }
        estimatedSize = nil
        estimateFailed = false
        estimatedPlan = nil
        guard !isExporting else {
            return
        }
        try? await Task.sleep(for: VideoEditorPacing.sizeEstimateSettle)
        guard !Task.isCancelled else {
            return
        }
        do {
            let size = try await plan.estimate()
            if !Task.isCancelled {
                estimatedSize = size
                estimatedPlan = plan
            }
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else {
                return
            }
            log.error("Size estimate failed: \(error.localizedDescription, privacy: .public) (\(ExportProgress.diagnosis(of: error), privacy: .public))")
            estimatedSize = nil
            estimateFailed = true
            estimatedPlan = plan
        }
    }

    private func export(to output: URL, creating folder: URL?, keepingProject: Bool) async -> Bool {
        let project = project, fileURL = fileURL, plan = VersionWriter.videoPlan(for: project, of: fileURL)
        let written = await exporting { progress in
            if let folder {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            }
            let outcome = try await VersionWriter.writeVideo(plan, of: project, original: fileURL, to: output, projects: keepingProject ? .app : nil, progress: progress)
            log.notice("Wrote the edit as \(plan.kind.rawValue, privacy: .public), passthrough \(outcome.passthrough, privacy: .public)")
        }
        if written, keepingProject {
            wrote(project, to: output)
        }
        return written
    }

    private func wrote(_ project: Project, to output: URL) {
        version = output
        savedProject = project
    }

    private func exporting(_ work: @escaping (_ progress: @escaping @Sendable (Double) -> Void) async throws -> Void) async -> Bool {
        guard exportTask == nil, !voiceover.isActive, !holdsExportForCaptions() else {
            return false
        }
        player.pause()
        exportFraction = nil
        let progress = PercentProgress { [weak self] percent in
            Task { @MainActor in
                guard let self, self.isExporting else {
                    return
                }
                self.exportFraction = Double(percent) / 100
                self.updateExportToast()
            }
        }
        let task = Task {
            defer {
                exportTask = nil
                exportFraction = nil
                showsExportToast = false
            }
            do {
                try await work(progress.report)
                return true
            } catch where Task.isCancelled {
                log.notice("Export cancelled")
                Toast.show("Export cancelled")
                return false
            } catch {
                log.error("Export failed: \(error.localizedDescription, privacy: .public) (\(ExportProgress.diagnosis(of: error), privacy: .public))")
                Toast.error("Couldn't export: \(ExportProgress.message(for: error))")
                return false
            }
        }
        exportTask = task
        updateExportToast()
        return await task.value
    }

    private func updateExportToast() {
        guard isExporting, !showsExportPanel else {
            if showsExportToast {
                showsExportToast = false
                Toast.dismiss()
            }
            return
        }
        if let exportFraction {
            Toast.progress("Exporting…", fraction: exportFraction)
        } else if !showsExportToast {
            Toast.show("Exporting…", duration: nil)
        }
        showsExportToast = true
    }

    func revealLastExport() {
        guard let lastExport, FileManager.default.fileExists(atPath: lastExport.path) else {
            Toast.error("Can't find the exported file. It may have been moved or deleted.")
            lastExport = nil
            return
        }
        NSWorkspace.shared.activateFileViewerSelecting([lastExport])
    }

    var showsExportPanel: Bool { sidePanel == .export }

    var showsInspector: Bool { sidePanel == .inspector }

    func toggleExportPanel() {
        setSidePanel(VideoSidePanel.toggling(.export, from: sidePanel))
    }

    @discardableResult
    func closeExportPanel() -> Bool {
        guard showsExportPanel else {
            return false
        }
        setSidePanel(nil)
        return true
    }

    func toggleInspector() {
        setSidePanel(VideoSidePanel.toggling(.inspector, from: sidePanel))
    }

    private func setSidePanel(_ panel: VideoSidePanel?) {
        sidePanel = panel
        if panel != .inspector {
            stylePreview = nil
        }
        updateExportToast()
    }

    @discardableResult
    func cancelExport() -> Bool {
        exportTask?.cancel()
        return exportTask != nil
    }

    func exportEnded() async {
        _ = await exportTask?.value
    }
}

extension VideoEditorModel {
    var isAnnotating: Bool { annotationTool != nil }

    var showsDrawTools: Bool { isAnnotating || toolAfterCrop != nil }

    func pickDrawTool(_ tool: EditorTool) {
        if isCropping {
            toolAfterCrop = nil
            applyCrop()
        }
        annotationStyle.tool = tool
        setAnnotationTool(tool)
    }

    @discardableResult
    func cropFromDrawTools() -> Bool {
        guard let tool = annotationTool else {
            return beginCrop()
        }
        setAnnotationTool(nil)
        guard beginCrop() else {
            setAnnotationTool(tool)
            return false
        }
        toolAfterCrop = tool
        return true
    }

    private func resumeDrawingAfterCrop() {
        guard let tool = toolAfterCrop else {
            return
        }
        toolAfterCrop = nil
        setAnnotationTool(tool)
    }

    var selectedAnnotation: AnnotationClip? { selectedClipID.flatMap(project.annotationClip) }

    var styleScale: CGFloat { max(1, project.canvasSize.width / 960) }
    var lineWidth: CGFloat { annotationStyle.width * styleScale }
    var fontSize: CGFloat { lineWidth * Annotation.textSizePerLineWidth }
    var draftStyle: AnnotationDraft.Style {
        let style = annotationStyle
        return AnnotationDraft.Style(
            color: nextColor, fill: style.fill, noteColor: style.noteColor, lineWidth: lineWidth, shape: style.shape,
            redaction: style.redaction, redactionAmount: style.redactionAmount, spotlight: nextSpotlightStyle, alignment: style.alignment, noteAlignment: style.noteAlignment,
            verticalAlignment: style.verticalAlignment, lineDash: style.lineDash, penLine: style.penLine,
            glow: style.glow ? style.objectStyle(for: .mark, scale: styleScale).shadow : nil, calloutOutline: style.calloutOutline
        )
    }

    func setAnnotationTool(_ tool: EditorTool?) {
        guard tool != annotationTool, tool != .crop, tool != .hand else {
            return
        }
        commitPendingText?()
        player.pause()
        endCropSilently()
        toolAfterCrop = nil
        annotationTool = tool
        if tool != nil, tool != .select {
            selectedClipID = selectedAnnotation == nil ? selectedClipID : nil
        }
        refreshPlayer()
    }

    private var palette: ShotCore.AnnotationPalette {
        ShotCore.AnnotationPalette(
            style: annotationStyle, editingText: editingText, editingTextIsNew: editingText != nil && editingClipID == nil,
            editingSelection: editingSelection, selection: selectedAnnotation?.annotation, tool: annotationTool, scale: styleScale,
            imageLength: max(project.canvasSize.width, project.canvasSize.height),
            sharedSpotlight: project.annotationClips.map(\.annotation).spotlightStyle
        )
    }

    private func adopt(_ changed: ShotCore.AnnotationPalette, coalescing key: String? = nil) {
        if changed.editingText != editingText {
            editingText = changed.editingText
        }
        if let restyled = changed.selection, let clip = selectedAnnotation, restyled != clip.annotation {
            commitAnnotation(restyled, id: clip.id, coalescing: key)
        }
        if changed.style != annotationStyle {
            annotationStyle = changed.style
        }
    }

    var paletteColor: RGBA {
        get { palette.color }
        set {
            var changed = palette
            changed.setColor(newValue)
            adopt(changed)
        }
    }

    var nextColor: RGBA { palette.nextColor }

    var showsStyle: Bool { palette.showsStyle }

    var sizesText: Bool { palette.sizesText }

    var paletteLineDash: LineDash? { palette.lineDash }

    func setLineDash(_ dash: LineDash) {
        var changed = palette
        changed.setLineDash(dash)
        adopt(changed)
    }

    var paletteShape: BoxShape? { palette.shape }

    func setShape(_ shape: BoxShape) {
        var changed = palette
        changed.setShape(shape)
        adopt(changed)
    }

    var palettePenLine: PenLine? { palette.penLine }

    func setPenLine(_ penLine: PenLine) {
        var changed = palette
        changed.setPenLine(penLine)
        adopt(changed)
    }

    var paletteGlow: Bool? { palette.glow }

    func setGlow(_ on: Bool) {
        var changed = palette
        changed.setGlow(on)
        adopt(changed)
    }

    var paletteOffersCalloutOutline: Bool { palette.offersCalloutOutline }
    var paletteCalloutOutline: RGBA? { palette.calloutOutline }

    func setCalloutOutline(_ outline: RGBA?) {
        var changed = palette
        changed.setCalloutOutline(outline)
        adopt(changed)
    }

    var paletteRedaction: Redaction? { palette.redaction }

    func setRedaction(_ redaction: Redaction) {
        var changed = palette
        changed.setRedaction(redaction)
        adopt(changed)
    }

    var paletteRedactionAmount: CGFloat { palette.redactionAmount }

    func setRedactionAmount(_ amount: CGFloat) {
        var changed = palette
        changed.setRedactionAmount(amount)
        adopt(changed)
    }

    var nextSpotlightStyle: SpotlightStyle { palette.nextSpotlightStyle }

    var paletteSpotlight: SpotlightStyle? { palette.spotlight }

    func setSpotlightShape(_ shape: BoxShape) {
        var changed = palette
        changed.setSpotlightShape(shape)
        adopt(changed)
    }

    func setSpotlightSoftEdge(_ softEdge: Double) {
        var changed = palette
        changed.setSpotlightSoftEdge(softEdge)
        adopt(changed)
    }

    func setSpotlightLook(effect: SpotlightStyle.Effect, strength: Double) {
        annotationStyle.spotlight.effect = effect
        annotationStyle.spotlight.strength = strength
        let changed = project.settingSpotlights(effect: effect, strength: strength)
        replaceProject(with: changed)
    }

    var paletteAlignment: TextAlign? { palette.alignment }

    func setAlignment(_ alignment: TextAlign) {
        var changed = palette
        changed.setAlignment(alignment)
        adopt(changed)
    }

    var paletteVerticalAlignment: VerticalTextAlign? { palette.verticalAlignment }

    func setVerticalAlignment(_ alignment: VerticalTextAlign) {
        var changed = palette
        changed.setVerticalAlignment(alignment)
        adopt(changed)
    }

    var paletteFinish: ShapeFinish? { palette.finish }

    func setFinish(_ finish: ShapeFinish) {
        var changed = palette
        changed.setFinish(finish)
        adopt(changed)
    }

    var paletteColorRow: StyleBarColorRow? { palette.colorRow }

    var paletteControls: [StyleBarControl] { palette.controls }

    var paletteShownSize: CGFloat? { palette.shownSize }

    var paletteSizeChoices: [CGFloat] { palette.sizeChoices }

    func setShownSize(_ size: CGFloat) {
        var changed = palette
        changed.setShownSize(size)
        adopt(changed)
    }

    func stepLineWidth(by steps: Int) {
        var changed = palette
        changed.stepLineWidth(by: steps)
        adopt(changed)
    }

    func beginColorPick() {
        history.stopCoalescing()
    }

    func pickCustom(_ color: RGBA) {
        var changed = palette
        changed.pickCustom(color)
        adopt(changed, coalescing: selectedClipID.map { "\($0)-custom" })
        let slot = changed.customSlot
        Preferences.changeEditorStyle { $0.customColors[slot] = color }
    }

    var lastCustom: RGBA? { palette.lastCustom }

    var canResetToolOptions: Bool { palette.canReset }

    func resetToolOptions() {
        let before = palette
        var changed = before
        changed.reset()
        guard changed != before else {
            return
        }
        history.stopCoalescing()
        adopt(changed)
        if let look = changed.sharedSpotlight, look != before.sharedSpotlight {
            setSpotlightLook(effect: look.effect, strength: look.strength)
        }
    }

    func previewAnnotation(_ annotation: Annotation?, replacing id: UUID? = nil, keepingTransform: Bool = true) {
        guard let annotation else {
            liveState = ([], [])
            compositeLive?.clear()
            refreshFrame()
            return
        }
        let existing = id.flatMap(project.annotationClip)
        let kept = keepingTransform ? existing : nil
        var clip = AnnotationClip(
            id: id ?? UUID(), annotation: annotation, start: existing?.start ?? playhead, duration: existing?.duration ?? AnnotationClip.defaultDuration,
            transform: kept?.transform ?? .identity, reveal: kept?.reveal ?? 1, animation: kept?.animation ?? ClipAnimation()
        )
        clip.entrance = kept?.entrance
        clip.exit = kept?.exit
        clip.playedBeforeStart = existing?.playedBeforeStart ?? 0
        liveState = (id.map { [$0] } ?? [], [clip])
        compositeLive?.set(hidden: liveState.hidden, drawn: liveState.drawn)
        refreshFrame()
    }

    func hideAnnotation(_ id: UUID) {
        liveState = ([id], [])
        compositeLive?.set(hidden: liveState.hidden, drawn: liveState.drawn)
        refreshFrame()
    }

    func escapeAnnotating() -> Bool {
        if selectedClipID != nil {
            selectedClipID = nil
            return true
        }
        guard isAnnotating else {
            return false
        }
        setAnnotationTool(nil)
        return true
    }

    func pauseForEditing() {
        player.pause()
    }

    private func refreshFrame() {
        guard itemIsComposite, !isPlaying, let item = player.currentItem, let composition = item.videoComposition else {
            return
        }
        item.videoComposition = composition.mutableCopy() as? AVVideoComposition
    }

    func addAnnotation(_ annotation: Annotation) {
        guard !isExporting else {
            return
        }
        var annotation = annotation
        if let kind = annotation.styleKind, annotation.style.isEmpty {
            annotation.style = annotationStyle.objectStyle(for: kind, scale: styleScale).restricted(to: kind, transparent: annotation.hasTransparency)
        }
        let (added, id) = project.adding(annotation: annotation, at: playhead)
        replaceProject(with: added)
        selectedClipID = id
    }

    func commitAnnotation(_ annotation: Annotation, id: UUID, coalescing key: String? = nil) {
        guard let changed = project.setting(annotation: annotation, ofClip: id), replaceProject(with: changed, coalescing: key) else {
            return
        }
        let clip = changed.annotationClip(id)
        liveState = ([id], clip.map { [$0] } ?? [])
        compositeLive?.set(hidden: liveState.hidden, drawn: liveState.drawn)
    }

    func setAnnotationText(_ id: UUID, to string: String, color: RGBA? = nil) {
        guard var annotation = project.annotationClip(id)?.annotation else {
            return
        }
        annotation.setText(string)
        if let color {
            annotation.color = color
        }
        commitAnnotation(annotation, id: id)
    }

    func renameAnnotation(_ id: UUID, to name: String) {
        guard var annotation = project.annotationClip(id)?.annotation else {
            return
        }
        annotation.rename(to: name)
        commitAnnotation(annotation, id: id)
    }

    func addImage(from url: URL) {
        guard let data = try? Data(contentsOf: url), let picture = AnnotationImage(fileData: data) else {
            Toast.error("Can't open \(url.lastPathComponent): it isn't an image Shot can read")
            return
        }
        if AnimatedPicture.isTooBig(data) {
            Toast.error("\(url.lastPathComponent) is over 20 MB, so only its first frame shows")
        }
        let image = picture.image
        let frame = shownFrame
        let scale = min(1, frame.width / 2 / CGFloat(image.width), frame.height / 2 / CGFloat(image.height))
        let size = CGSize(width: CGFloat(image.width) * scale, height: CGFloat(image.height) * scale)
        let rect = CGRect(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2, width: size.width, height: size.height)
        addAnnotation(Annotation(kind: .image(picture, rect: rect), color: annotationStyle.color, lineWidth: lineWidth))
    }
}

extension VideoEditorModel {
    var shownProject: Project {
        project.showing(cropping: cropTarget)
    }

    var shownFrame: CGRect {
        let shown = shownProject
        return shown.frameCrop == nil ? CGRect(origin: .zero, size: shown.canvasSize) : shown.outputRect
    }

    var isCropping: Bool { cropTarget != nil }

    func beginCrop() -> Bool {
        guard !isExporting, !isAnnotating, cropTarget == nil else {
            return false
        }
        if let id = selectedClipID, project.annotationClip(id) == nil, beginClipCrop(id) {
            return true
        }
        beginFrameCrop()
        return true
    }

    func beginFrameCrop() {
        guard !isExporting, project.canvasSize.width > 0 else {
            return
        }
        player.pause()
        cropDraft = CropEditing.draft(project.frameCrop ?? CGRect(origin: .zero, size: project.canvasSize), holding: cropAspect)
        cropTarget = .frame
        refreshPlayer()
    }

    @discardableResult
    func beginClipCrop(_ id: UUID) -> Bool {
        guard !isExporting, let clip = project.clip(id), clip.size.width > 0, clip.size.height > 0 else {
            return false
        }
        player.pause()
        selectedClipID = id
        if !(clip.start..<clip.end).contains(playhead) {
            seekTimeline(to: clip.start)
        }
        cropDraft = CropEditing.draft(LayerGeometry.keptRect(of: clip), holding: cropAspect)
        cropTarget = .clip(id)
        refreshPlayer()
        return true
    }

    var cropBounds: CGRect? {
        project.cropBounds(of: cropTarget)
    }

    func applyCrop() {
        guard let target = cropTarget, let draft = cropDraft, let bounds = cropBounds else {
            return
        }
        let changed = project.applying(cropDraft: draft, bounds: bounds, to: target)
        cropTarget = nil
        cropDraft = nil
        defer { resumeDrawingAfterCrop() }
        guard let changed, replaceProject(with: changed) else {
            refreshPlayer()
            return
        }
    }

    func cancelCrop() {
        guard cropTarget != nil else {
            return
        }
        endCropSilently()
        refreshPlayer()
        resumeDrawingAfterCrop()
    }

    private func endCropSilently() {
        cropTarget = nil
        cropDraft = nil
    }

    private func endCropForUndo() {
        guard cropTarget != nil else {
            return
        }
        endCropSilently()
        refreshPlayer()
        resumeDrawingAfterCrop()
    }

    func resetCrop() {
        cropDraft = cropBounds
    }

    func chooseCropAspect(_ aspect: CropAspect) {
        cropAspect = aspect
        if let draft = cropDraft {
            cropDraft = CropEditing.draft(draft, holding: aspect)
        }
    }

    func removeFrameCrop() {
        _ = replaceProject(with: project.setting(frameCrop: nil))
    }

    func removeClipCrop() {
        if let id = selectedClipID, let changed = project.setting(crop: nil, of: id) {
            _ = replaceProject(with: changed)
        }
    }
}

extension VideoEditorModel {
    var selectedValues: PropertyValues? {
        selectedClipID.flatMap { project.values(ofClip: $0, at: playhead) }
    }

    var selectedAnimation: ClipAnimation? {
        selectedClipID.flatMap(project.animation(ofClip:))
    }

    func setValues(_ values: PropertyValues, of id: UUID? = nil) {
        guard !isExporting, let id = id ?? selectedClipID else {
            return
        }
        guard let changed = (dragOrigin ?? project).setting(values: values, ofClip: id, at: playhead) else {
            return
        }
        replaceProject(with: changed)
    }

    func toggleKeyframe(_ property: AnimatedProperty) {
        guard !isExporting, let id = selectedClipID, let changed = project.togglingKeyframe(property, ofClip: id, at: playhead) else {
            return
        }
        replaceProject(with: changed)
    }

    func toggleAllKeyframes() {
        guard !isExporting, let id = selectedClipID, let start = project.clipStart(id), let animation = project.animation(ofClip: id) else {
            return
        }
        let properties = project.keyableProperties(ofClip: id)
        let relative = max(0, playhead - start)
        let anyHere = properties.contains { animation.hasKeyframe($0, at: relative) }
        var changed = project
        for property in properties where anyHere == animation.hasKeyframe(property, at: relative) {
            changed = changed.togglingKeyframe(property, ofClip: id, at: playhead) ?? changed
        }
        guard changed != project else {
            return
        }
        replaceProject(with: changed)
    }

    var clickZoomState: Project.ClickZoomState { project.clickZoomState(clicks: clicks, source: fileURL) }

    var canZoomOnClicks: Bool { clickZoomState == .ready && !isExporting }

    func zoomOnClicks() {
        guard canZoomOnClicks, let clicks, let changed = project.zoomingOnClicks(clicks.clicks, source: fileURL),
              replaceProject(with: changed) else {
            return
        }
        selectedKeyframe = nil
        selectClip(changed.main.clips.first { !$0.animation.isEmpty }?.id)
        Toast.show("Added zoom keyframes. Select one to adjust or delete it.")
    }

    private func keepClicks(through saved: Project) {
        guard let clicks else {
            return
        }
        let kept = RecordedClicks(clicks: saved.clicksKept(clicks.clicks, source: fileURL))
        do {
            try kept.write(for: fileURL)
        } catch {
            log.error("Saving the clicks failed: \(error.localizedDescription, privacy: .public)")
            try? FileManager.default.removeItem(at: RecordedClicks.sidecarURL(for: fileURL))
        }
    }

    func setEdgePreset(_ preset: EdgeAnimation.Preset?, on edge: AnimationEdge) {
        guard let id = selectedClipID else {
            return
        }
        let current = project.edgeAnimation(edge, ofClip: id)
        var animation = current
        if let preset {
            animation = EdgeAnimation(preset: preset, length: current?.length ?? EdgeAnimation.defaultLength, side: current?.side ?? .left)
        } else {
            animation = nil
        }
        setEdge(animation, on: edge, ofClip: id)
    }

    func setEdgeSide(_ side: EdgeAnimation.Side, on edge: AnimationEdge) {
        guard let id = selectedClipID, var animation = project.edgeAnimation(edge, ofClip: id) else {
            return
        }
        animation.side = side
        setEdge(animation, on: edge, ofClip: id)
    }

    func setEdgeLength(_ length: Double, on edge: AnimationEdge) {
        guard let id = selectedClipID, var animation = project.edgeAnimation(edge, ofClip: id) else {
            return
        }
        animation.length = length
        if let changed = project.setting(animation, on: edge, ofClip: id) {
            replaceProject(with: changed, coalescing: "edgeLength-\(edge)-\(id)")
        }
    }

    func setDraggingEdgeLength(_ dragging: Bool, on edge: AnimationEdge) {
        let before = dragOrigin
        setDraggingStyle(dragging)
        if !dragging, let id = selectedClipID, before?.edgeAnimation(edge, ofClip: id) != project.edgeAnimation(edge, ofClip: id) {
            previewEdge(edge, ofClip: id)
        }
    }

    func dragEdge(_ edge: AnimationEdge, ofClip id: UUID, toTimeline time: Double) {
        if let changed = dragOrigin?.draggingEdge(edge, ofClip: id, toTimeline: time) {
            project = changed
        }
    }

    func nudgeEdge(_ edge: AnimationEdge, ofClip id: UUID, by seconds: Double) {
        guard var animation = project.edgeAnimation(edge, ofClip: id) else {
            return
        }
        animation.length += seconds
        setEdge(animation, on: edge, ofClip: id)
    }

    private func setEdge(_ animation: EdgeAnimation?, on edge: AnimationEdge, ofClip id: UUID) {
        guard !isExporting, let changed = project.setting(animation, on: edge, ofClip: id), replaceProject(with: changed) else {
            return
        }
        previewEdge(edge, ofClip: id)
    }

    private func previewEdge(_ edge: AnimationEdge, ofClip id: UUID) {
        player.pause()
        edgePreview = nil
        pendingEdgePreview = project.edgePreview(edge, ofClip: id)
    }

    private func playPendingEdgePreview() {
        guard let preview = pendingEdgePreview else {
            return
        }
        pendingEdgePreview = nil
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            seekTimeline(to: preview.rest)
            return
        }
        edgePreview = preview
        seek(to: preview.plays.lowerBound)
        player.play()
    }

    private func endEdgePreview(reaching time: Double) {
        guard let preview = edgePreview, time >= preview.plays.upperBound - Self.edgePreviewStopSlack else {
            return
        }
        edgePreview = nil
        player.pause()
        seek(to: preview.rest)
    }

    func selectKeyframe(_ time: Double?) {
        selectedKeyframe = time
        if let time, let id = selectedClipID, let start = project.clipStart(id) {
            seekTimeline(to: min(start + time, project.duration))
        }
    }

    func setKeyframeEasing(_ easing: Easing) {
        guard !isExporting, let id = selectedClipID, let time = selectedKeyframe, let changed = project.settingEasing(easing, ofClip: id, at: time), changed != project else {
            return
        }
        replaceProject(with: changed)
    }

    func deleteSelectedKeyframe() -> Bool {
        guard let id = selectedClipID, let time = selectedKeyframe, !isExporting else {
            return false
        }
        selectedKeyframe = nil
        if let changed = project.removingKeyframes(ofClip: id, at: time) {
            replaceProject(with: changed)
        }
        return true
    }

    func clearKeyframes() {
        guard !isExporting, let id = selectedClipID, let animation = project.animation(ofClip: id), !animation.isEmpty else {
            return
        }
        var changed = project
        for time in animation.times {
            changed = changed.removingKeyframes(ofClip: id, at: time) ?? changed
        }
        selectedKeyframe = nil
        replaceProject(with: changed)
    }

    var selectedClipIsAtDefaults: Bool {
        selectedClipID.map(project.isAtDefaults(clip:)) ?? true
    }

    func resetSelectedClip() {
        guard !isExporting, let id = selectedClipID, let changed = project.resetting(clip: id) else {
            return
        }
        selectedKeyframe = nil
        replaceProject(with: changed)
    }

    func moveKeyframe(_ id: UUID, from time: Double, toTimeline target: Double) {
        guard let origin = dragOrigin, let start = origin.clipStart(id), let moved = origin.movingKeyframes(ofClip: id, from: time, to: target - start) else {
            return
        }
        project = moved
        selectedKeyframe = min(max(target - start, 0), origin.clip(id)?.length ?? origin.annotationClip(id)?.duration ?? 0)
    }
}

extension VideoEditorModel: StyleEditing {
    var targetStyleKind: StyleKind? {
        if let note = selectedAnnotation {
            return note.annotation.styleKind
        }
        guard let clip = selectedClip, clip.size.width > 0, clip.size.height > 0 else {
            return nil
        }
        return .image
    }

    var targetHasTransparency: Bool {
        selectedAnnotation?.annotation.hasTransparency ?? false
    }

    var targetStyle: ObjectStyle {
        selectedAnnotation?.annotation.style ?? selectedClip?.style ?? ObjectStyle()
    }

    var targetCornerRadius: CGFloat {
        (selectedAnnotation.map { $0.annotation.cornerRadius ?? 0 } ?? selectedClip?.cornerRadius ?? 0) / scale
    }

    var scale: CGFloat { styleScale }

    func newBorder(_ kind: Border.Kind) -> Border {
        guard kind != .hairline, let styleKind = targetStyleKind else {
            return .hairline
        }
        let widths = Border.widths(kind, on: styleKind)
        let textColor = styleKind == .text ? selectedAnnotation?.annotation.color.contrastingInk : nil
        let color = targetStyle.border?.color ?? textColor ?? RGBA(1, 1, 1)
        return Border(kind: kind, lineWidth: widths[widths.count / 2] * scale, color: color)
    }

    func setTargetStyle(_ style: ObjectStyle) {
        restyleTarget { $0 = style }
        stylePreview = nil
    }

    func resetTargetStyle() {
        guard let kind = targetStyleKind else {
            return
        }
        if let sticker = selectedAnnotation?.annotation, sticker.isSticker, let defaults = sticker.editorDefaultStyle(scale: scale) {
            restyleTarget(defaults, cornerRadius: nil)
            stylePreview = nil
            return
        }
        restyleTarget(kind.defaultStyle.scaled(by: scale), cornerRadius: kind.takesCorners ? kind.defaultCornerRadius * scale : nil)
        stylePreview = nil
    }

    func setShadowElevation(_ points: CGFloat) {
        restyleTarget { $0.shadow?.elevation = points * scale }
    }

    func setShadowOpacity(_ opacity: CGFloat) {
        restyleTarget { $0.shadow?.opacity = opacity }
    }

    func setBorderWidth(_ points: CGFloat) {
        restyleTarget { $0.border?.lineWidth = points * scale }
    }

    func setBorderColor(_ color: RGBA) {
        restyleTarget { $0.border?.color = color }
    }

    func pickBorderColor(_ color: RGBA) {
        lastBorderColor = color
        restyleTarget(coalescing: selectedClipID.map { "\($0)-border-color" }) { $0.border?.color = color }
    }

    func setTargetCornerRadius(_ points: CGFloat) {
        let radius = max(0, points * scale)
        if let note = selectedAnnotation {
            guard note.annotation.styleKind?.takesCorners == true else {
                return
            }
            var annotation = note.annotation
            annotation.cornerRadius = radius == 0 ? nil : radius
            commitAnnotation(annotation, id: note.id)
            refreshFrame()
        } else if let id = selectedClipID, targetStyleKind != nil, let changed = project.setting(cornerRadius: radius, of: id) {
            replaceProject(with: changed)
        }
    }

    func setDraggingStyle(_ dragging: Bool) {
        if dragging {
            beginDrag()
        } else {
            endDrag()
        }
    }

    private func restyleTarget(coalescing key: String? = nil, _ change: (inout ObjectStyle) -> Void) {
        var style = targetStyle
        change(&style)
        restyleTarget(style, cornerRadius: nil, coalescing: key)
    }

    private func restyleTarget(_ style: ObjectStyle, cornerRadius: CGFloat?, coalescing key: String? = nil) {
        guard let kind = targetStyleKind else {
            return
        }
        if let note = selectedAnnotation {
            var annotation = note.annotation
            annotation.style = style.restricted(to: kind, transparent: annotation.hasTransparency)
            if let cornerRadius, annotation.takesCornerRadius {
                annotation.cornerRadius = cornerRadius == 0 ? nil : cornerRadius
            }
            commitAnnotation(annotation, id: note.id, coalescing: key)
            if !annotation.isSticker {
                rememberStyle(annotation.style, of: kind)
            }
            refreshFrame()
        } else if let id = selectedClipID, var changed = project.setting(style: style, of: id) {
            if let cornerRadius {
                changed = changed.setting(cornerRadius: cornerRadius, of: id) ?? changed
            }
            replaceProject(with: changed, coalescing: key)
            compositeLive?.set(style: changed.clip(id)?.style, ofClip: id)
            refreshFrame()
        }
    }

    private func rememberStyle(_ style: ObjectStyle, of kind: StyleKind) {
        let points = style.scaled(by: 1 / scale)
        annotationStyle.objectStyles[kind] = points
        Preferences.changeEditorStyle { $0.objectStyles[kind] = points }
    }

    func copyStyle() {
        guard let kind = targetStyleKind else {
            Toast.error("Select a clip, image, shape, arrow or text to copy its style")
            return
        }
        StyleClipboard.copied = CopiedStyle(style: targetStyle.scaled(by: 1 / scale), cornerRadius: targetCornerRadius, source: kind, fromShape: selectedAnnotation?.annotation.roundsShape == true)
        Toast.done("Copied style")
    }

    var canPasteStyle: Bool { StyleClipboard.copied != nil && targetStyleKind != nil && editingText == nil }

    func pasteStyle() {
        guard let copied = StyleClipboard.copied, let kind = targetStyleKind, editingText == nil else {
            return
        }
        let transparent = copied.style.border?.kind == .outline && targetHasTransparency
        let style = copied.pasted(on: targetStyle, of: kind, transparent: transparent, scale: scale)
        restyleTarget(style, cornerRadius: copied.pastedCornerRadius(on: kind, ontoShape: selectedAnnotation?.annotation.roundsShape == true, scale: scale))
    }

    @discardableResult
    func replaceProject(with changed: Project, recording: Bool = true, coalescing key: String? = nil) -> Bool {
        guard !isExporting, !voiceover.isActive, changed != project else {
            return false
        }
        history.recordChange(from: edit, recording: recording && dragOrigin == nil, coalescing: key)
        project = changed
        return true
    }

    private func previewStyle() {
        if selectedAnnotation == nil, targetStyleKind != nil, let clip = selectedClip {
            compositeLive?.set(style: stylePreview ?? clip.style, ofClip: clip.id)
            refreshFrame()
            return
        }
        var shown: AnnotationClip?
        if let stylePreview, var clip = selectedAnnotation, let kind = clip.annotation.styleKind {
            clip.annotation.style = stylePreview.restricted(to: kind, transparent: clip.annotation.hasTransparency)
            styledPreviewClip = clip.id
            shown = clip
        } else if let id = styledPreviewClip {
            styledPreviewClip = nil
            shown = project.annotationClip(id)
        }
        guard let shown else {
            return
        }
        liveState = ([shown.id], [shown])
        compositeLive?.set(hidden: liveState.hidden, drawn: liveState.drawn)
        refreshFrame()
    }
}

@MainActor
private final class ThumbnailSource {
    let generator: AVAssetImageGenerator
    var cache = ThumbnailCache<CGImage>()

    init(url: URL, maximumSize: CGSize) {
        generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = maximumSize
    }
}

struct LaneDropPreview {
    let clip: UUID
    let range: Range<Double>
    let drop: LaneDrop
    let result: Project
}

extension VideoEditorModel {
    var recentStickers: [Sticker.Source] { StickerRecents.decode(storedRecentStickers) }

    func openStickerPicker() {
        guard !isExporting else {
            return
        }
        commitPendingText?()
        showsStickerPicker = true
    }

    func placeSticker(_ source: Sticker.Source, keepsPickerOpen: Bool = false) {
        guard !isExporting else {
            return
        }
        commitPendingText?()
        if isCropping {
            applyCrop()
        }
        guard let added = project.adding(sticker: Sticker(source), at: playhead, in: shownFrame, scale: styleScale) else {
            Toast.error("Couldn't place that sticker")
            return
        }
        storedRecentStickers = StickerRecents.adding(source, to: storedRecentStickers)
        if annotationTool != .select {
            setAnnotationTool(.select)
        }
        replaceProject(with: added.project)
        selectedClipID = added.clip
        refreshFrame()
        if !keepsPickerOpen {
            showsStickerPicker = false
        }
    }

    var paletteSticker: StickerStyleState? {
        guard let annotation = selectedAnnotation?.annotation, editingText == nil else {
            return nil
        }
        return annotation.stickerStyle
    }

    func setStickerColor(_ color: RGBA) {
        tintSticker(color)
    }

    func pickStickerCustom(_ color: RGBA) {
        guard let note = selectedAnnotation, paletteSticker?.takesTint == true else {
            return
        }
        tintSticker(color, coalescing: "\(note.id)-custom")
        let slot = palette.customSlot
        annotationStyle.customColors[slot] = color
        Preferences.changeEditorStyle { $0.customColors[slot] = color }
    }

    private func tintSticker(_ color: RGBA, coalescing key: String? = nil) {
        guard let note = selectedAnnotation, paletteSticker?.takesTint == true, let tinted = note.annotation.tintingSticker(Sticker.storedTint(for: color)) else {
            return
        }
        commitAnnotation(tinted, id: note.id, coalescing: key)
        refreshFrame()
    }

    func editSelectedStickerText() -> Bool {
        guard !isExporting, let id = selectedClipID else {
            return false
        }
        return editStickerTextInCanvas?(id) ?? false
    }

    func setStickerText(_ typed: String, of id: UUID) {
        guard let annotation = project.annotationClip(id)?.annotation, let relabeled = annotation.relabelingSticker(Sticker.storedText(for: typed)) else {
            return
        }
        commitAnnotation(relabeled, id: id)
        refreshFrame()
    }

    func setStickerEdge(_ on: Bool) {
        guard let note = selectedAnnotation, paletteSticker != nil else {
            return
        }
        var annotation = note.annotation
        annotation.style = annotation.styleWithEdge(on, scale: styleScale)
        commitAnnotation(annotation, id: note.id)
        refreshFrame()
    }

    func setStickerShadow(_ on: Bool) {
        guard let note = selectedAnnotation, paletteSticker?.isSticker == true else {
            return
        }
        var annotation = note.annotation
        annotation.style = annotation.styleWithShadow(on, scale: styleScale)
        commitAnnotation(annotation, id: note.id)
        refreshFrame()
    }
}

