import ShotCore
import SwiftUI

struct TracksView: View {
    static let rulerHeight: CGFloat = 14
    static let baseHeight: CGFloat = rulerHeight + LaneLayout.gap + LaneLayout.mainHeight

    static func extraHeight(for project: Project) -> CGFloat {
        layout(for: project).height - baseHeight
    }

    static func layout(for project: Project) -> LaneLayout {
        LaneLayout(project, top: rulerHeight + LaneLayout.gap)
    }

    private enum Gesture {
        case scrub
        case select(anchor: Double)
        case trimMain(TrimHandle, edge: Double, speed: Double)
        case move(UUID, grab: Double)
        case trim(UUID, TrimHandle)
        case keyframe(UUID, time: Double)
        case edgeLength(UUID, AnimationEdge)
        case ignored
    }

    private struct ThumbnailRequest: Hashable {
        var source: URL
        var duration: Double
        var aspectRatio: CGFloat
        var count: Int
        var height: CGFloat
    }

    let model: VideoEditorModel
    let height: CGFloat
    @State private var scroll = ScrollPosition()
    @State private var scrollX: CGFloat = 0
    @State private var gesture: (kind: Gesture, startX: CGFloat, pointsPerSecond: CGFloat)?
    @State private var pinchStart: Double?
    @State private var hoveredTrack: Int?
    @FocusState private var focusedSwitch: LaneSwitch?
    @State private var renaming: UUID?
    @Environment(\.textSize) private var textSize

    var body: some View {
        let layout = Self.layout(for: model.timelineProject)
        GeometryReader { geometry in
            let viewWidth = max(1, geometry.size.width - LaneLayout.labelWidth)
            let width = viewWidth * model.zoom
            let timeline = TrimTimeline(duration: model.fitDuration, minX: 0, width: width)
            let pointsPerSecond = width / CGFloat(max(model.fitDuration, .leastNonzeroMagnitude))
            let lead = model.timelineProject.trimmedLead
            let leadX = CGFloat(lead) * pointsPerSecond
            let originX = LaneLayout.labelWidth + leadX
            let reach = model.timelineProject.tracks.indices.flatMap(model.timelineProject.trimmedEnds).map(\.end).max() ?? 0
            ScrollView([.horizontal, .vertical], showsIndicators: false) {
                lanes(timeline, layout: layout, leadX: leadX)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(Text("Timeline"))
                    .offset(x: originX)
                    .frame(width: LaneLayout.labelWidth + max(width, leadX + CGFloat(reach) * pointsPerSecond), height: layout.height, alignment: .topLeading)
                    .overlay(alignment: .topLeading) { laneNames(layout).offset(x: scrollX) }
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        if case .active(let point) = phase {
                            let track = layout.lane(at: point.y)?.track
                            hoveredTrack = track
                        } else {
                            hoveredTrack = nil
                        }
                    }
                    .gesture(drag(timeline, layout: layout, originX: originX))
                    .overlay {
                        RightClickMenu { point in
                            menu(at: point, layout: layout, originX: originX, pointsPerSecond: pointsPerSecond)
                        }
                        .accessibilityHidden(true)
                    }
                    .task(id: thumbnailRequests(width: width)) {
                        try? await Task.sleep(for: VideoEditorPacing.thumbnailRequestsSettle)
                        guard !Task.isCancelled else {
                            return
                        }
                        for request in thumbnailRequests(width: width) {
                            await model.loadThumbnails(of: request.source, duration: request.duration, aspectRatio: request.aspectRatio, count: request.count, height: request.height)
                        }
                    }
            }
            .scrollPosition($scroll)
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.x } action: { _, new in
                scrollX = new
            }
            .onChange(of: model.zoom) { old, new in
                let oldWidth = viewWidth * CGFloat(old)
                let oldX = oldWidth * CGFloat((model.playhead + lead) / max(model.fitDuration, .leastNonzeroMagnitude)) - scrollX
                let anchor = (0...viewWidth).contains(oldX) ? oldX : viewWidth / 2
                let time = Double((scrollX + anchor) / oldWidth) * model.fitDuration
                scroll.scrollTo(x: TimelineZoom.offset(keeping: time, atViewX: anchor, duration: model.fitDuration, zoom: new, viewWidth: viewWidth))
            }
            .modifier(FollowPlayhead(model: model, scroll: $scroll, timeline: timeline, leadX: leadX, scrollX: scrollX, viewWidth: viewWidth))
            .simultaneousGesture(MagnifyGesture()
                .onChanged { value in
                    pinchStart = pinchStart ?? model.zoom
                    model.setZoom(pinchStart! * value.magnification)
                }
                .onEnded { _ in pinchStart = nil })
        }
        .frame(height: height)
        .accessibilityElement(children: .contain)
        .help("Drag to scrub. Drag the yellow handles to trim, a clip to move it and its edges to trim it, and an annotation or picture up or down to restack it. Shift-drag to select a section, then press Delete to cut it. Right-click a lane for its options.")
        .allowsHitTesting(!model.isExporting && !model.isVoiceoverBusy)
    }

    private func thumbnailRequests(width: CGFloat) -> [ThumbnailRequest] {
        var requests: [ThumbnailRequest] = []
        for (index, track) in model.timelineProject.tracks.enumerated() where track.kind == .video {
            for clip in track.clips where clip.size.height > 0 && !requests.contains(where: { $0.source == clip.source }) {
                let height = index == 0 ? LaneLayout.mainHeight : LaneLayout.pictureHeight
                let slowest = min(1, model.project.tracks.flatMap(\.clips).filter { $0.source == clip.source }.map(\.speed).min() ?? 1)
                let wholeWidth = width * clip.sourceDuration / slowest / max(model.fitDuration, .leastNonzeroMagnitude)
                let aspect = clip.size.width / clip.size.height
                requests.append(ThumbnailRequest(source: clip.source, duration: clip.sourceDuration, aspectRatio: aspect, count: min(300, TrimTimeline.thumbnailCount(width: wholeWidth, height: height, aspectRatio: aspect)), height: height))
            }
        }
        return requests
    }

    private func lanes(_ timeline: TrimTimeline, layout: LaneLayout, leadX: CGFloat) -> some View {
        let pointsPerSecond = timeline.width / CGFloat(max(model.fitDuration, .leastNonzeroMagnitude))
        let project = model.timelineProject
        return ZStack(alignment: .topLeading) {
            ruler(timeline, pointsPerSecond: pointsPerSecond)
                .accessibilityHidden(true)
            ForEach(layout.lanes.filter { project.tracks.indices.contains($0.track) }, id: \.track) { lane in
                ForEach(project.tracks[lane.track].annotations) { clip in
                    annotationClip(clip, isCaption: project.tracks[lane.track].isCaptions, height: lane.height, pointsPerSecond: pointsPerSecond)
                        .opacity(model.laneDrop?.clip == clip.id ? 0.4 : 1)
                        .offset(x: CGFloat(clip.start) * pointsPerSecond, y: lane.y)
                }
                ForEach(Array(project.trimmedEnds(ofTrack: lane.track).enumerated()), id: \.offset) { _, end in
                    clip(end, in: lane, of: project.tracks[lane.track], named: project.laneName(ofTrack: lane.track), pointsPerSecond: pointsPerSecond, trimmed: true)
                        .accessibilityHidden(true)
                }
                ForEach(project.tracks[lane.track].clips) { clip in
                    self.clip(clip, in: lane, of: project.tracks[lane.track], named: project.laneName(ofTrack: lane.track), pointsPerSecond: pointsPerSecond)
                        .opacity(model.laneDrop?.clip == clip.id ? 0.4 : 1)
                }
            }
            ForEach(layout.lanes.filter { project.tracks.indices.contains($0.track) }, id: \.track) { lane in
                ForEach(project.tracks[lane.track].clips.filter(\.animatesAtItsEnds)) { clip in
                    edgeRamps(ofClip: clip.id, from: 0, height: lane.height, pointsPerSecond: pointsPerSecond)
                        .offset(y: lane.y)
                }
            }
            if let take = model.liveTake, let index = project.voiceoverTrackIndex, let lane = layout.lane(ofTrack: index) {
                LiveTakeBand(model: model, take: take, height: lane.height, pointsPerSecond: pointsPerSecond)
                    .offset(x: CGFloat(take.start) * pointsPerSecond + Self.clipGap, y: lane.y)
                    .accessibilityHidden(true)
            }
            if let preview = model.laneDrop {
                laneDropMarker(preview, layout: layout, pointsPerSecond: pointsPerSecond)
                    .accessibilityHidden(true)
            }
            if let selection = model.selection, let main = layout.lane(ofTrack: 0) {
                let from = timeline.x(for: selection.lowerBound), to = timeline.x(for: selection.upperBound)
                Rectangle().fill(Theme.selection.opacity(0.2))
                    .inkBorder(Rectangle(), width: 1.5, color: Theme.selection)
                    .frame(width: max(0, to - from), height: layout.height - (layout.lanes.first?.y ?? main.y))
                    .offset(x: from, y: layout.lanes.first?.y ?? main.y)
                    .allowsHitTesting(false)
                    .accessibilityElement()
                    .accessibilityLabel(Text("Selected section"))
                    .accessibilityValue(Text("\(Timecode.string(selection.lowerBound)) to \(Timecode.string(selection.upperBound))"))
            }
            if let preview = model.pausePreview {
                ForEach(Array(preview.pauses.enumerated()), id: \.offset) { index, pause in
                    pauseMarker(index, pause, preview: preview, timeline: timeline, layout: layout)
                }
            }
            if let id = model.selectedClipID, let animation = model.selectedAnimation, let start = project.clipStart(id), let lane = layout.lane(ofTrack: trackIndex(of: id)) {
                ForEach(animation.times, id: \.self) { time in
                    let selected = model.selectedKeyframe.map { abs($0 - time) <= Keyframes.tolerance } ?? false
                    diamond(selected: selected)
                        .offset(x: timeline.x(for: start + time) - 6, y: lane.y + lane.height - 6)
                        .accessibilityElement()
                        .accessibilityLabel(Text("Keyframe"))
                        .accessibilityValue(Text(Timecode.string(start + time)))
                        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
                        .accessibilityAction { model.selectKeyframe(time) }
                }
            }
            if let main = layout.lane(ofTrack: 0), let first = project.main.clips.first, let last = project.main.clips.last {
                handle(.start, height: main.height).offset(x: timeline.x(for: first.start), y: main.y)
                    .accessibilityHidden(true)
                handle(.end, height: main.height).offset(x: timeline.x(for: last.end) - TrimTimeline.handleWidth, y: main.y)
                    .accessibilityHidden(true)
                ForEach(project.speedMarks, id: \.range.lowerBound) { mark in
                    SpeedBadge(speed: mark.speed)
                        .offset(x: timeline.x(for: mark.range.lowerBound) + 6, y: main.y + main.height - 22)
                        .allowsHitTesting(false)
                }
                ForEach(project.mainCutMarks, id: \.time) { mark in
                    CutBadge(length: mark.length)
                        .frame(width: CutBadge.centringFrameWidth)
                        .offset(x: CGFloat(mark.time) * pointsPerSecond - CutBadge.centringFrameWidth / 2, y: main.y + 4)
                        .allowsHitTesting(false)
                }
            }
            Playhead(model: model, timeline: timeline, height: layout.height - Self.rulerHeight + 8)
                .offset(y: Self.rulerHeight - 6)
                .modifier(TimelineAccessibility(model: model, label: Text("Playhead")))
                .accessibilitySortPriority(1)
            ForEach(layout.lanes.filter { project.tracks.indices.contains($0.track) }, id: \.track) { lane in
                ForEach(animatedItems(on: project.tracks[lane.track]), id: \.self) { id in
                    ForEach(project.edgeWedges(ofClip: id, pointsPerSecond: pointsPerSecond), id: \.edge) { wedge in
                        edgeControl(wedge, ofClip: id, in: lane)
                    }
                }
            }
        }
    }

    private func animatedItems(on track: Track) -> [UUID] {
        track.clips.filter(\.animatesAtItsEnds).map(\.id) + track.annotations.filter(\.animatesAtItsEnds).map(\.id)
    }

    private func edgeRamps(ofClip id: UUID, from originX: CGFloat, height: CGFloat, pointsPerSecond: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(model.timelineProject.edgeWedges(ofClip: id, pointsPerSecond: pointsPerSecond), id: \.edge) { wedge in
                let ramp = EdgeRamp(rising: wedge.edge == .entrance)
                ramp.fill(Color.black.opacity(0.3))
                    .overlay { ramp.slope.stroke(Color.white.opacity(0.85), lineWidth: 1) }
                    .frame(width: width(of: wedge), height: height)
                    .offset(x: min(wedge.outerX, wedge.handleX) - originX)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func width(of wedge: EdgeWedge) -> CGFloat {
        max(1, abs(wedge.handleX - wedge.outerX))
    }

    private func edgeControl(_ wedge: EdgeWedge, ofClip id: UUID, in lane: LaneLayout.Lane) -> some View {
        Color.clear
            .frame(width: width(of: wedge), height: lane.height)
            .offset(x: min(wedge.outerX, wedge.handleX), y: lane.y)
            .allowsHitTesting(false)
            .overlay(alignment: .topLeading) {
                if model.selectedClipID == id {
                    Circle().fill(Theme.selection)
                        .inkBorder(Circle(), width: 1.5, color: .white)
                        .frame(width: Self.edgeHandleSize, height: Self.edgeHandleSize)
                        .offset(x: wedge.handleX - Self.edgeHandleSize / 2, y: lane.y - Self.edgeHandleSize / 2 + 2)
                        .allowsHitTesting(false)
                }
            }
            .accessibilityElement()
            .accessibilityLabel(wedge.edge == .entrance ? Text("In animation") : Text("Out animation"))
            .accessibilityValue(Text(verbatim: VideoInspectorPanel.lengthLabel(wedge.length)))
            .accessibilityAdjustableAction { model.nudgeEdge(wedge.edge, ofClip: id, by: $0 == .increment ? Self.edgeNudge : -Self.edgeNudge) }
    }

    private static let edgeHandleSize: CGFloat = 10
    private static let edgeNudge = 0.1

    private func pauseMarker(_ index: Int, _ pause: Range<Double>, preview: PausePreview, timeline: TrimTimeline, layout: LaneLayout) -> some View {
        let from = timeline.x(for: pause.lowerBound), to = timeline.x(for: pause.upperBound)
        let top = layout.lanes.first?.y ?? 0
        let kept = preview.isKept(index)
        let color = kept ? Theme.tertiaryText : Theme.red
        return Rectangle().fill(kept ? Color.clear : Theme.red.opacity(0.28))
            .inkBorder(Rectangle(), width: 1.5, color: color)
            .frame(width: max(2, to - from), height: layout.height - top)
            .offset(x: from, y: top)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(kept ? Text("Pause to keep") : Text("Pause to cut"))
            .accessibilityValue(Text("\(Timecode.string(pause.lowerBound)) to \(Timecode.string(pause.upperBound))"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { model.togglePause(index) }
    }

    @ViewBuilder
    private func laneDropMarker(_ preview: LaneDropPreview, layout: LaneLayout, pointsPerSecond: CGFloat) -> some View {
        let project = model.timelineProject
        let x = CGFloat(preview.range.lowerBound) * pointsPerSecond
        let width = max(CGFloat(preview.range.upperBound - preview.range.lowerBound) * pointsPerSecond, 8)
        let onto: Int? = if case let .onto(track) = preview.drop, preview.result.trackID(of: preview.clip) == project.tracks[track].id { track } else { nil }
        if let onto, let lane = layout.lane(ofTrack: onto) {
            RoundedRectangle(cornerRadius: Theme.Radius.tiny, style: .circular)
                .fill(Theme.yellow.opacity(0.45))
                .inkBorder(RoundedRectangle(cornerRadius: Theme.Radius.tiny, style: .circular), width: 2, dash: [4, 3])
                .frame(width: width, height: lane.height)
                .offset(x: x, y: lane.y)
                .allowsHitTesting(false)
        } else {
            let index: Int = switch preview.drop {
            case let .onto(track): track + 1
            case let .insert(track): track
            }
            let below = project.stackedTrackIndices.last { $0 < index } ?? 0
            let y = layout.lane(ofTrack: below)?.y ?? 0
            Capsule().fill(Theme.pink)
                .inkBorder(Capsule(), width: 2)
                .frame(width: width, height: 8)
                .offset(x: x, y: y - LaneLayout.gap / 2 - 4)
                .allowsHitTesting(false)
        }
    }

    private func menu(at point: CGPoint, layout: LaneLayout, originX: CGFloat, pointsPerSecond: CGFloat) -> NSMenu? {
        let project = model.timelineProject
        guard let index = layout.lane(at: point.y)?.track, project.tracks.indices.contains(index) else {
            return nil
        }
        let track = project.tracks[index]
        let time = Double((point.x - originX) / pointsPerSecond)
        let onNames = point.x - scrollX < LaneLayout.labelWidth
        let note = onNames ? nil : track.annotations.first { time >= $0.start && time <= $0.end }?.id
        let id = note ?? (onNames ? nil : track.clips.first { time >= $0.start && time <= $0.end }?.id)
        if let id {
            model.selectClip(id)
        }
        let menu = NSMenu.editor(onNames ? [] : model.timelineMenuGroups(for: id, at: time)) { command in
            guard command == .rename || command == .editCaption else {
                model.perform(command, on: id, at: time)
                return
            }
            renaming = id
        }
        if track.isCaptions {
            menu.addGroup([ClosureMenuItem(String(localized: "Save Caption File…")) { model.saveCaptionFile() }])
        }
        menu.addGroup(LaneControl.allCases.filter { $0.applies(to: track.kind) }.map { control in
            ClosureMenuItem(String(localized: control.menuTitle(isOn: track[keyPath: control.flag]))) { model.toggle(control.flag, ofTrack: index) }
        })
        if track.kind == .overlay {
            menu.addGroup([ClosureMenuItem(String(localized: "Delete Track")) { model.deleteTrack(index) }])
        }
        return menu
    }

    private func laneNames(_ layout: LaneLayout) -> some View {
        let project = model.timelineProject
        return ZStack(alignment: .topLeading) {
            VideoEditorSurface.controls
                .frame(width: LaneLayout.labelWidth - 6, height: layout.height)
            ForEach(layout.lanes.filter { project.tracks.indices.contains($0.track) }, id: \.track) { lane in
                let track = project.tracks[lane.track]
                let name = Self.title(project.laneName(ofTrack: lane.track))
                HStack(spacing: 0) {
                    Text(name)
                        .font(.scaled(10.5))
                        .foregroundStyle(ContrastAware(standard: Theme.secondaryText, increased: Theme.ink))
                        .lineLimit(1)
                        .fixedSize()
                    Spacer(minLength: 2)
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 0) {
                            ForEach(LaneControl.allCases.filter { $0.applies(to: track.kind) }, id: \.self) { control in
                                laneButton(control, track: lane.track, isOn: track[keyPath: control.flag])
                                    .opacity(showsControl(control, onTrack: lane.track, isOn: track[keyPath: control.flag]) ? 1 : 0)
                            }
                        }
                        Color.clear.frame(width: 0)
                    }
                }
                .padding(.leading, 4)
                .padding(.trailing, 2)
                .frame(width: LaneLayout.labelWidth, height: lane.height)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text(name))
                .accessibilityActions { laneActions(onTrack: lane.track) }
                .offset(y: lane.y)
            }
        }
        .frame(width: LaneLayout.labelWidth, height: layout.height, alignment: .topLeading)
    }

    private static func title(_ name: LaneLayout.Name) -> LocalizedStringResource {
        switch name {
        case .draw: LocalizedStringResource("Draw", comment: "Video editor timeline: the name of a lane of arrows, shapes and other marks.")
        case .text: LocalizedStringResource("Text", comment: "Video editor timeline: the name of a lane of text annotations.")
        case .video: LocalizedStringResource("Video", comment: "Video editor timeline: the name of the recording's lane, or of an added video's.")
        case .sound: LocalizedStringResource("Sound", comment: "Video editor timeline: the name of the recording's sound lane, or of an added sound's.")
        case .voiceover: LocalizedStringResource("Voiceover", comment: "Video editor: voiceover, the voice the person records over the video from the playhead. Names both its timeline lane and the button that records it.")
        case .captions: LocalizedStringResource("Captions", comment: "Video editor: captions, the words spoken in the video shown as text. Names both its timeline lane and the button that makes them.")
        }
    }

    private func showsControl(_ control: LaneControl, onTrack index: Int, isOn: Bool) -> Bool {
        hoveredTrack == index || focusedSwitch?.track == index || isOn
    }

    @ViewBuilder
    private func laneActions(onTrack index: Int) -> some View {
        if model.timelineProject.tracks.indices.contains(index) {
            let track = model.timelineProject.tracks[index]
            ForEach(LaneControl.allCases.filter { $0.applies(to: track.kind) }, id: \.self) { control in
                Button(control.menuTitle(isOn: track[keyPath: control.flag])) { model.toggle(control.flag, ofTrack: index) }
            }
            if track.kind == .overlay {
                Button("Delete Track") { model.deleteTrack(index) }
            }
        }
    }

    private func laneButton(_ control: LaneControl, track: Int, isOn: Bool) -> some View {
        Button { model.toggle(control.flag, ofTrack: track) } label: {
            Image(systemName: control.symbol(isOn: isOn))
                .font(.scaled(10, weight: .semibold))
                .foregroundStyle(isOn ? AnyShapeStyle(Theme.ink) : AnyShapeStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink)))
                .frame(width: 14, height: 16)
                .background(isOn ? Theme.hover : .clear, in: RoundedRectangle(cornerRadius: Theme.Radius.tiny, style: .circular))
                .contentShape(Rectangle())
        }
        .buttonStyle(.halo(radius: Theme.Radius.tiny))
        .focused($focusedSwitch, equals: LaneSwitch(track: track, control: control))
        .themeTip(control.tip(isOn: isOn))
        .accessibilityLabel(Text(control.menuTitle(isOn: isOn)))
    }

    private func ruler(_ timeline: TrimTimeline, pointsPerSecond: CGFloat) -> some View {
        let interval = TimelineRuler.interval(pointsPerSecond: pointsPerSecond)
        let ticks = TimelineRuler.ticks(duration: model.fitDuration, interval: interval)
        return Canvas { context, size in
            for time in ticks {
                let x = timeline.x(for: time)
                context.fill(Path(CGRect(x: x, y: size.height - 4, width: 1, height: 4)), with: .color(Theme.tertiaryText.opacity(0.6)))
                context.draw(Text(TimelineRuler.label(time, interval: interval)).font(ScaledFont.scaled(10, weight: .medium, design: .monospaced).resolved(textSize)).foregroundStyle(Theme.tertiaryText), at: CGPoint(x: x + 3, y: size.height / 2 - 1), anchor: .leading)
            }
        }
        .frame(width: timeline.width, height: Self.rulerHeight)
        .allowsHitTesting(false)
    }

    private func isSelected(_ clip: Clip) -> Bool {
        guard let selected = model.selectedClipID else {
            return false
        }
        return clip.id == selected || clip.linkedID == selected
    }

    private func clip(_ clip: Clip, in lane: LaneLayout.Lane, of track: Track, named name: LaneLayout.Name, pointsPerSecond: CGFloat, trimmed: Bool = false) -> some View {
        Group {
            if track.kind == .audio {
                soundClip(clip, height: lane.height, pointsPerSecond: pointsPerSecond, trimmed: trimmed, voice: track.isVoiceover)
            } else {
                pictureClip(clip, height: lane.height, pointsPerSecond: pointsPerSecond, trimmed: trimmed)
            }
        }
        .saturation(trimmed ? 0 : 1)
        .opacity(trimmed ? 0.35 : 1)
        .offset(x: CGFloat(clip.start) * pointsPerSecond + Self.clipGap, y: lane.y)
        .accessibilityElement()
        .accessibilityLabel(Text(Self.title(name)))
        .accessibilityValue(Text("\(Timecode.string(clip.start)) to \(Timecode.string(clip.end))"))
        .accessibilityAddTraits(isSelected(clip) ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { model.selectClip(clip.id) }
    }

    private static let clipGap: CGFloat = 1

    private func clipShape() -> RoundedRectangle {
        RoundedRectangle(cornerRadius: Theme.Radius.control, style: .circular)
    }

    private func clipEdge(selected: Bool) -> (width: CGFloat, color: Color) {
        selected ? (2, Theme.selection) : (1, Color(light: Theme.line.opacity(0.12), dark: .white.opacity(0.2)))
    }

    private func pictureClip(_ clip: Clip, height: CGFloat, pointsPerSecond: CGFloat, trimmed: Bool) -> some View {
        let width = max(1, CGFloat(clip.length) * pointsPerSecond - Self.clipGap * 2)
        let selected = !trimmed && isSelected(clip)
        let thumbnails = model.thumbnailSets[clip.source] ?? []
        let tile = max(1, height * clip.size.width / max(clip.size.height, 1))
        return Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black))
            guard !thumbnails.isEmpty else {
                return
            }
            for index in 0..<Int((size.width / tile).rounded(.up)) {
                let time = clip.sourceStart + (Double(index) + 0.5) * Double(tile / pointsPerSecond) * clip.speed
                let slot = min(thumbnails.count - 1, max(0, Int(time / max(clip.sourceDuration, .leastNonzeroMagnitude) * Double(thumbnails.count))))
                if let image = thumbnails[slot] {
                    context.draw(Image(decorative: image, scale: 2), in: CGRect(x: CGFloat(index) * tile, y: 0, width: tile, height: size.height))
                }
            }
        }
        .frame(width: width, height: height)
        .clipShape(clipShape())
        .inkBorder(clipShape(), width: clipEdge(selected: selected).width, color: clipEdge(selected: selected).color)
        .allowsHitTesting(false)
    }

    private func soundClip(_ clip: Clip, height: CGFloat, pointsPerSecond: CGFloat, trimmed: Bool, voice: Bool) -> some View {
        let width = max(1, CGFloat(clip.length) * pointsPerSecond - Self.clipGap * 2)
        let selected = !trimmed && isSelected(clip)
        let waveform = model.waveforms[clip.source]
        let volume = Float(clip.volume)
        return Canvas { context, size in
            guard let waveform else {
                return
            }
            let peaks = waveform.peaks(in: clip.sourceStart..<clip.sourceEnd, count: max(1, Int(size.width / 2)))
            let mid = size.height / 2
            let barWidth = size.width / CGFloat(peaks.count)
            var path = Path()
            for (index, peak) in peaks.enumerated() {
                let x = CGFloat(index) * barWidth
                let high = min(peak.max * volume, 1), low = max(peak.min * volume, -1)
                let level = CGFloat(VoiceWaveform.level(of: WaveformPeak(min: low, max: high)))
                let (up, down) = voice ? (level, level) : (CGFloat(high), CGFloat(-low))
                let top = mid - up * (mid - 3)
                let bottom = mid + down * (mid - 3)
                path.addRect(CGRect(x: x, y: top, width: max(1, barWidth - 0.5), height: max(1, bottom - top)))
            }
            context.fill(path, with: .color(soundGreen))
        }
        .frame(width: width, height: height)
        .background(soundGreen.opacity(0.12))
        .clipShape(clipShape())
        .inkBorder(clipShape(), width: clipEdge(selected: selected).width, color: clipEdge(selected: selected).color)
        .allowsHitTesting(false)
        .task(id: clip.source) { await model.loadWaveform(for: clip.source) }
    }

    private func annotationClip(_ clip: AnnotationClip, isCaption: Bool, height: CGFloat, pointsPerSecond: CGFloat) -> some View {
        let width = max(1, CGFloat(clip.duration) * pointsPerSecond - Self.clipGap * 2)
        let selected = model.selectedClipID == clip.id
        let isRenaming = renaming == clip.id
        return HStack(spacing: 5) {
            Image(systemName: clip.annotation.layerSymbol).font(.scaled(10, weight: .semibold))
            Text(verbatim: isCaption ? clip.annotation.text ?? "" : clip.annotation.layerName).font(.scaled(11, weight: selected ? .semibold : .regular)).lineLimit(1)
                .opacity(isRenaming ? 0 : 1)
        }
        .foregroundStyle(selected ? Color.white : annotationText)
        .padding(.horizontal, 8)
        .frame(width: width, height: height, alignment: .leading)
        .background(alignment: .topLeading) {
            edgeRamps(ofClip: clip.id, from: CGFloat(clip.start) * pointsPerSecond + Self.clipGap, height: height, pointsPerSecond: pointsPerSecond)
        }
        .background(selected ? Theme.selection : annotationFill, in: clipShape())
        .clipShape(clipShape())
        .inkBorder(clipShape(), width: selected ? 1.5 : 1, color: selected ? .white : Color(light: Theme.line.opacity(0.1), dark: .white.opacity(0.14)))
        .allowsHitTesting(false)
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: isCaption ? clip.annotation.text ?? "" : clip.annotation.layerName))
        .accessibilityValue(Text("\(Timecode.string(clip.start)) to \(Timecode.string(clip.end))"))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { model.selectClip(clip.id) }
        .offset(x: Self.clipGap)
        .overlay(alignment: .leading) {
            if isRenaming {
                LayerNameField(name: isCaption ? clip.annotation.text ?? "" : clip.annotation.layerName, fontSize: 11, placeholder: isCaption ? "Caption" : "Name", onCommit: { name in
                    renaming = nil
                    if isCaption {
                        model.setCaptionText(clip.id, to: name)
                    } else {
                        model.renameAnnotation(clip.id, to: name)
                    }
                }, onCancel: { renaming = nil })
                .frame(width: max(width - 24, 140))
                .padding(.leading, 22)
            }
        }
    }

    private func trackIndex(of id: UUID) -> Int {
        model.timelineProject.tracks.firstIndex { $0.clips.contains { $0.id == id } || $0.annotations.contains { $0.id == id } } ?? 0
    }

    private func diamond(selected: Bool) -> some View {
        Rectangle()
            .fill(selected ? Theme.selection : Theme.yellow)
            .inkBorder(Rectangle(), width: 1.5, color: selected ? .white : Theme.line)
            .frame(width: 9, height: 9)
            .rotationEffect(.degrees(45))
            .frame(width: 12, height: 12)
            .allowsHitTesting(false)
    }

    private func handle(_ edge: TrimHandle, height: CGFloat) -> some View {
        let r = Theme.Radius.control
        let shape = UnevenRoundedRectangle(topLeadingRadius: edge == .start ? r : 0, bottomLeadingRadius: edge == .start ? r : 0,
                                           bottomTrailingRadius: edge == .end ? r : 0, topTrailingRadius: edge == .end ? r : 0, style: .circular)
        return shape.fill(Theme.yellow)
            .inkBorder(shape, width: 1.5, color: Color(light: Theme.line, dark: .clear))
            .frame(width: TrimTimeline.handleWidth, height: height)
            .allowsHitTesting(false)
    }

    private func drag(_ timeline: TrimTimeline, layout: LaneLayout, originX: CGFloat) -> some SwiftUI.Gesture {
        let pointsPerSecond = timeline.width / CGFloat(max(model.fitDuration, .leastNonzeroMagnitude))
        return DragGesture(minimumDistance: 0)
            .onChanged { value in
                if gesture == nil {
                    let onNames = value.startLocation.x - scrollX < LaneLayout.labelWidth
                    let point = CGPoint(x: value.startLocation.x - originX, y: value.startLocation.y)
                    gesture = (onNames ? .ignored : start(point, timeline: timeline, layout: layout), value.startLocation.x, pointsPerSecond)
                }
                guard let gesture else {
                    return
                }
                let time = Double((value.location.x - originX) / gesture.pointsPerSecond)
                let reach = Double(Snapping.reach / gesture.pointsPerSecond)
                switch gesture.kind {
                case .scrub:
                    model.scrub(toTimeline: time, snapThreshold: reach)
                case .select(let anchor):
                    model.select(fromTimeline: anchor, toTimeline: time)
                case .trimMain(let handle, let edge, let speed):
                    model.drag(handle, to: edge + Double((value.location.x - gesture.startX) / gesture.pointsPerSecond) * speed)
                case .move(let id, let grab):
                    let drop = model.timelineProject.stackedTrackIndices.contains(trackIndex(of: id)) ? layout.laneDrop(at: value.location.y, in: model.timelineProject) : nil
                    model.moveClip(id, toStart: time - grab, snapThreshold: reach, drop: drop)
                case .trim(let id, let handle):
                    model.trimClip(id, handle, toTimeline: time, snapThreshold: reach)
                case .keyframe(let id, let original):
                    model.moveKeyframe(id, from: original, toTimeline: time)
                case .edgeLength(let id, let edge):
                    model.dragEdge(edge, ofClip: id, toTimeline: time)
                case .ignored:
                    break
                }
            }
            .onEnded { _ in
                switch gesture?.kind {
                case .select, .ignored:
                    gesture = nil
                    return
                case .edgeLength(_, let edge):
                    gesture = nil
                    model.setDraggingEdgeLength(false, on: edge)
                    return
                default:
                    break
                }
                gesture = nil
                model.endDrag()
            }
    }

    private func start(_ point: CGPoint, timeline: TrimTimeline, layout: LaneLayout) -> Gesture {
        let pointsPerSecond = timeline.width / CGFloat(max(model.fitDuration, .leastNonzeroMagnitude))
        let time = Double(point.x / pointsPerSecond)
        let project = model.timelineProject
        let lane = layout.lane(at: point.y)
        if lane != nil, let preview = model.pausePreview, let index = preview.index(at: time, tolerance: Double(4 / pointsPerSecond)) {
            model.togglePause(index)
            return .ignored
        }
        if NSEvent.modifierFlags.contains(.shift), lane != nil {
            model.selectClip(nil as UUID?)
            return .select(anchor: min(time, project.duration))
        }
        model.beginDrag()
        model.clearSelection()
        if let id = model.selectedClipID, let selected = layout.lane(ofTrack: trackIndex(of: id)),
           let edge = EdgeWedge.grabbed(among: project.edgeWedges(ofClip: id, pointsPerSecond: pointsPerSecond), at: point.x, belowTop: point.y - selected.y) {
            return .edgeLength(id, edge)
        }
        if let id = model.selectedClipID, let animation = model.selectedAnimation, let start = project.clipStart(id), let keyed = layout.lane(ofTrack: trackIndex(of: id)) {
            for time in animation.times where abs(point.x - timeline.x(for: start + time)) <= 8 && abs(point.y - (keyed.y + keyed.height)) <= 9 {
                model.selectKeyframe(time)
                return .keyframe(id, time: time)
            }
        }
        guard let lane else {
            return .scrub
        }
        let clip = project.tracks[lane.track].clips.first { point.x >= timeline.x(for: $0.start) && point.x <= timeline.x(for: $0.end) }
        let note = project.tracks[lane.track].annotations.first { point.x >= timeline.x(for: $0.start) && point.x <= timeline.x(for: $0.end) }
        if let note {
            if NSApp.currentEvent?.clickCount == 2 {
                renaming = note.id
            }
            return startEditing(note.id, start: note.start, end: note.end, point: point, timeline: timeline, time: time)
        }
        let followsMain = clip.map { picked in project.main.clips.contains { $0.linkedID == picked.id } } ?? false
        if lane.track == 0 {
            let reach = TrimTimeline.handleWidth + TrimTimeline.slop
            if let first = project.main.clips.first, let last = project.main.clips.last {
                if abs(point.x - timeline.x(for: first.start)) <= reach, point.x < timeline.x(for: first.start) + reach {
                    return .trimMain(.start, edge: first.sourceStart, speed: first.speed)
                }
                if abs(point.x - timeline.x(for: last.end)) <= reach, point.x > timeline.x(for: last.end) - reach {
                    return .trimMain(.end, edge: last.sourceEnd, speed: last.speed)
                }
            }
            model.selectClip(clip?.id)
            return .scrub
        }
        guard let clip else {
            model.selectClip(nil as UUID?)
            return .scrub
        }
        if followsMain {
            model.selectClip(clip.id)
            return .scrub
        }
        return startEditing(clip.id, start: clip.start, end: clip.end, point: point, timeline: timeline, time: time)
    }

    private func startEditing(_ id: UUID, start: Double, end: Double, point: CGPoint, timeline: TrimTimeline, time: Double) -> Gesture {
        model.selectClip(id)
        let pointsPerSecond = timeline.width / CGFloat(max(model.fitDuration, .leastNonzeroMagnitude))
        let zone = min(Snapping.reach, CGFloat(end - start) * pointsPerSecond / 3)
        let reach = Snapping.reach
        if abs(point.x - timeline.x(for: start)) <= reach, point.x - timeline.x(for: start) < zone {
            return .trim(id, .start)
        }
        if abs(point.x - timeline.x(for: end)) <= reach, timeline.x(for: end) - point.x < zone {
            return .trim(id, .end)
        }
        return .move(id, grab: time - start)
    }
}

private struct EdgeRamp: Shape {
    let rising: Bool

    func path(in rect: CGRect) -> Path {
        var path = slope.path(in: rect)
        path.addLine(to: CGPoint(x: rising ? rect.minX : rect.maxX, y: rect.minY))
        path.closeSubpath()
        return path
    }

    var slope: EdgeSlope { EdgeSlope(rising: rising) }
}

private struct EdgeSlope: Shape {
    let rising: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rising ? rect.minX : rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rising ? rect.maxX : rect.minX, y: rect.minY))
        return path
    }
}

struct Playhead: View {
    let model: VideoEditorModel
    let timeline: TrimTimeline
    let height: CGFloat

    private static let color = Color(light: Theme.line, dark: .white)

    var body: some View {
        VStack(spacing: -2) {
            UnevenRoundedRectangle(topLeadingRadius: 2, bottomLeadingRadius: 6, bottomTrailingRadius: 6, topTrailingRadius: 2, style: .circular)
                .fill(Self.color)
                .frame(width: 12, height: 12)
            Rectangle()
                .fill(Self.color)
                .frame(width: 2)
        }
        .frame(width: 12, height: height)
        .shadow(color: Color(light: .clear, dark: .black.opacity(0.5)), radius: 0.5)
        .offset(x: timeline.x(for: model.playhead) - 6)
        .allowsHitTesting(false)
    }
}

private struct CutBadge: View {
    static let centringFrameWidth: CGFloat = 120

    let length: Double

    var body: some View {
        HStack(spacing: 3) {
            Text("Cut", comment: "Video editor timeline: the badge where a section was cut out, before its length, as in CUT 1.2s.")
                .textCase(.uppercase)
            Text(verbatim: Duration.seconds(length).formatted(.units(allowed: [.seconds], width: .narrow, fractionalPart: .show(length: 1))))
        }
        .font(.scaled(9.5, weight: .bold))
        .foregroundStyle(.white)
        .padding(.horizontal, 5)
        .padding(.vertical, 1)
        .background(Theme.line, in: RoundedRectangle(cornerRadius: Theme.Radius.tiny, style: .circular))
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

private struct SpeedBadge: View {
    let speed: Double

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: speed > 1 ? "forward.fill" : "backward.fill")
                .font(.scaled(8, weight: .bold))
            Text(verbatim: SectionSpeed.label(speed))
        }
        .font(.scaled(9.5, weight: .bold))
        .foregroundStyle(.white)
        .padding(.horizontal, 5)
        .padding(.vertical, 1)
        .background(Theme.selection, in: RoundedRectangle(cornerRadius: Theme.Radius.tiny, style: .circular))
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Speed \(SectionSpeed.label(speed))"))
    }
}

let soundGreen = Color(light: Color(hex: 0x248A3D), dark: Color(hex: 0x34C759))
private let annotationFill = Color(light: Color(hex: 0xDCD6F2), dark: Color(hex: 0x4A3D7A))
private let annotationText = Color(light: Color(hex: 0x2E2660), dark: Color(hex: 0xEDEBE6))

struct TimelineAccessibility: ViewModifier {
    let model: VideoEditorModel
    let label: Text

    func body(content: Content) -> some View {
        content
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityValue(Text("\(Timecode.string(model.playhead)) of \(Timecode.string(model.keptLength))"))
            .accessibilityAdjustableAction { model.nudgePlayhead(bySeconds: $0 == .increment ? 1 : -1) }
    }
}

private struct FollowPlayhead: ViewModifier {
    let model: VideoEditorModel
    @Binding var scroll: ScrollPosition
    let timeline: TrimTimeline
    let leadX: CGFloat
    let scrollX: CGFloat
    let viewWidth: CGFloat

    func body(content: Content) -> some View {
        content.onChange(of: model.playhead) {
            let x = timeline.x(for: model.playhead) + leadX
            if model.isPlaying, x < scrollX || x > scrollX + viewWidth - 24 {
                scroll.scrollTo(x: max(0, x - viewWidth * 0.2))
            }
        }
    }
}

private struct LaneSwitch: Hashable {
    let track: Int
    let control: LaneControl
}

private enum LaneControl: CaseIterable {
    case lock, hide, mute

    var flag: WritableKeyPath<Track, Bool> {
        switch self {
        case .lock: \.isLocked
        case .hide: \.isHidden
        case .mute: \.isMuted
        }
    }

    func applies(to kind: Track.Kind) -> Bool {
        switch self {
        case .lock: true
        case .hide: kind != .audio
        case .mute: kind == .audio
        }
    }

    func symbol(isOn: Bool) -> String {
        switch self {
        case .lock: isOn ? "lock.fill" : "lock.open"
        case .hide: isOn ? "eye.slash" : "eye"
        case .mute: isOn ? "speaker.slash.fill" : "speaker.wave.2.fill"
        }
    }

    func menuTitle(isOn: Bool) -> LocalizedStringResource {
        switch self {
        case .lock: isOn ? "Unlock Track" : "Lock Track"
        case .hide: isOn ? "Show Track" : "Hide Track"
        case .mute: isOn ? "Unmute Track" : "Mute Track"
        }
    }

    func tip(isOn: Bool) -> LocalizedStringResource {
        switch self {
        case .lock: isOn ? "Unlock the track" : "Lock the track, so Split and new annotations leave it alone"
        case .hide: isOn ? "Show the track" : "Hide the track"
        case .mute: isOn ? "Unmute the track" : "Mute the track"
        }
    }
}

private struct LiveTakeBand: View {
    let model: VideoEditorModel
    let take: VideoEditorModel.LiveTake
    let height: CGFloat
    let pointsPerSecond: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let reach = take.stoppedAt ?? model.timelineProject.duration
        let width = max(1, CGFloat(reach - take.start) * pointsPerSecond - 2)
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.control, style: .circular)
        TimelineView(.animation(paused: take.stoppedAt != nil)) { _ in
            Canvas { context, size in
                let recorded = take.recordedEnd(playhead: model.playhead) - take.start
                let filled = min(size.width, CGFloat(recorded) * pointsPerSecond)
                context.fill(Path(CGRect(x: 0, y: 0, width: filled, height: size.height)), with: .color(soundGreen.opacity(0.12)))
                let slot = 2 / Double(max(pointsPerSecond, .leastNonzeroMagnitude))
                let waveform = model.liveWaveform
                let bars = VoiceWaveform.bars(of: waveform, every: slot, through: recorded)
                let mid = size.height / 2
                var path = Path()
                for (index, peak) in bars.enumerated() {
                    let age = min(recorded, waveform.duration) - Double(index + 1) * slot
                    let grown = take.stoppedAt != nil || reduceMotion ? 1 : CGFloat(VoiceWaveform.grown(age: age))
                    let reach = CGFloat(VoiceWaveform.level(of: peak)) * grown * (mid - 3)
                    path.addRect(CGRect(x: CGFloat(index) * 2, y: mid - reach, width: 1.5, height: max(1, reach * 2)))
                }
                context.fill(path, with: .color(soundGreen))
            }
        }
        .frame(width: width, height: height)
        .background(soundGreen.opacity(0.04))
        .clipShape(shape)
        .inkBorder(shape, width: 1, color: soundGreen.opacity(0.5), dash: take.stoppedAt == nil ? [4, 3] : [])
        .animation(reduceMotion ? nil : .smooth(duration: 0.3), value: take.stoppedAt)
        .allowsHitTesting(false)
    }
}
