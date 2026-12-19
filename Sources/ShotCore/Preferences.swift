import Foundation
import os

private let log = Logger.shot("preferences")

public enum PreferenceKey {
    public static let playSound = "playSound"
    public static let saveFolder = "saveFolder"
    public static let filePrefix = "filePrefix"
    public static let imageFormat = "imageFormat"
    public static let downscaleRetina = "downscaleRetina"
    public static let saveAfterCapture = "saveAfterCapture"
    public static let copyAfterCapture = "copyAfterCapture"
    public static let editorSavesOverOriginal = "editorSavesOverOriginal"
    public static let quickAccessAfterCapture = "quickAccessAfterCapture"
    public static let openEditorAfterCapture = "openEditorAfterCapture"
    public static let captureShowsCursor = "captureShowsCursor"
    public static let excludesMenuBar = "excludesMenuBar"
    public static let showsMenuBarIcon = "showsMenuBarIcon"
    public static let showMagnifier = "showMagnifier"
    public static let showCrosshair = "showCrosshair"
    public static let browserPageOnly = "browserPageOnly"
    public static let showSizeLabel = "showSizeLabel"
    public static let windowShadow = "windowShadow"
    public static let quickAccessPosition = "quickAccessPosition"
    public static let quickAccessDuration = "quickAccessDuration"
    public static let recordingFPS = "recordingFPS"
    public static let recordShowsCursor = "recordShowsCursor"
    public static let recordShowsClicks = "recordShowsClicks"
    public static let recordMicrophone = "recordMicrophone"
    public static let microphoneDeviceID = "microphoneDeviceID"
    public static let microphoneDeviceName = "microphoneDeviceName"
    public static let recordSystemAudio = "recordSystemAudio"
    public static let isolateVoiceover = "isolateVoiceover"
    public static let showRecordingBorder = "showRecordingBorder"
    public static let copyAfterRecording = "copyAfterRecording"
    public static let openEditorAfterRecording = "openEditorAfterRecording"
    public static let recordCamera = "recordCamera"
    public static let adjustBeforeRecording = "adjustBeforeRecording"
    public static let cameraDeviceID = "cameraDeviceID"
    public static let cameraDeviceName = "cameraDeviceName"
    public static let cameraSize = "cameraSize"
    public static let cameraPlaceX = "cameraPlaceX"
    public static let cameraPlaceY = "cameraPlaceY"
    public static let replacesSystemScreenshots = "replacesSystemScreenshots"
    public static let videoExportFormat = "videoExportFormat"
    public static let gifFrameRate = "gifFrameRate"
    public static let gifWidth = "gifWidth"
    public static let editorTool = "editorTool"
    public static let editorColor = "editorColor"
    public static let editorNoteColor = "editorNoteColor"
    public static let editorHighlightColor = "editorHighlightColor"
    public static let editorFill = "editorFill"
    public static let editorCustomColors = "editorCustomColors"
    public static let recentCustomColors = "recentCustomColors"
    public static let editorWidth = "editorWidth"
    public static let editorLineWidth = "editorLineWidth"
    public static let editorShape = "editorShape"
    public static let editorLineDash = "editorLineDash"
    public static let editorRedaction = "editorRedaction"
    public static let editorRedactionAmount = "editorRedactionAmount"
    public static let editorSpotlight = "editorSpotlight"
    public static let editorAlignment = "editorAlignment"
    public static let editorNoteAlignment = "editorNoteAlignment"
    public static let editorVerticalAlignment = "editorNoteVerticalAlignment"
    public static let editorPenLine = "editorPenLine"
    public static let editorCalloutOutline = "editorCalloutOutline"
    public static let editorObjectStyles = "editorObjectStyles"
    public static let editorCropAspect = "editorCropAspect"
    public static let newCaptureStyle = "newCaptureStyle"
    public static let galleryTileSize = "galleryTileSize"
    public static let captureSubfolder = "captureSubfolder"
    public static let galleryShowsSidebar = "galleryShowsSidebar"
    public static let galleryFolderSidebarWidth = "galleryFolderSidebarWidth"
    public static let editorRecentStickers = "editorRecentStickers"
    public static let appSidebarWidth = "appSidebarWidth"
    public static let textSize = "textSize"
    public static let appearance = "appearance"
    public static let screenshotTarget = "screenshotTarget"
    public static let recordTarget = "recordTarget"
    public static let disabledSystemScreenshots = "disabledSystemScreenshots"
    public static let gaveBackTextCaptureKey = "gaveBackTextCaptureKey"
    public static let gaveBackFullScreenKey = "gaveBackFullScreenKey"
    public static let keptSelectionAids = "keptSelectionAids"
    public static let onboarding = "onboarding"

    public static func hotkey(_ action: ShotAction) -> String { "hotkey.\(action.rawValue)" }
}

public enum QuickAccessPosition: String, CaseIterable, Sendable {
    case left, right
}

public struct Preferences {
    public static var defaultSaveFolder: String {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Pictures/Shot").path
    }

    public static let defaultFilePrefix = "Shot"

    public static var defaults: [String: Any] {
        var values: [String: Any] = [
            PreferenceKey.playSound: true,
            PreferenceKey.saveFolder: defaultSaveFolder,
            PreferenceKey.filePrefix: defaultFilePrefix,
            PreferenceKey.imageFormat: ImageFormat.png.rawValue,
            PreferenceKey.downscaleRetina: false,
            PreferenceKey.saveAfterCapture: true,
            PreferenceKey.copyAfterCapture: true,
            PreferenceKey.editorSavesOverOriginal: true,
            PreferenceKey.quickAccessAfterCapture: true,
            PreferenceKey.openEditorAfterCapture: false,
            PreferenceKey.captureShowsCursor: false,
            PreferenceKey.excludesMenuBar: false,
            PreferenceKey.showsMenuBarIcon: true,
            PreferenceKey.showMagnifier: false,
            PreferenceKey.showCrosshair: false,
            PreferenceKey.browserPageOnly: false,
            PreferenceKey.showSizeLabel: false,
            PreferenceKey.windowShadow: false,
            PreferenceKey.quickAccessPosition: QuickAccessPosition.left.rawValue,
            PreferenceKey.quickAccessDuration: 8.0,
            PreferenceKey.recordingFPS: RecordingFrameRate.default,
            PreferenceKey.recordShowsCursor: true,
            PreferenceKey.recordShowsClicks: false,
            PreferenceKey.recordMicrophone: false,
            PreferenceKey.microphoneDeviceID: "",
            PreferenceKey.microphoneDeviceName: "",
            PreferenceKey.recordSystemAudio: false,
            PreferenceKey.isolateVoiceover: true,
            PreferenceKey.showRecordingBorder: true,
            PreferenceKey.copyAfterRecording: true,
            PreferenceKey.openEditorAfterRecording: false,
            PreferenceKey.recordCamera: false,
            PreferenceKey.adjustBeforeRecording: false,
            PreferenceKey.cameraDeviceID: "",
            PreferenceKey.cameraDeviceName: "",
            PreferenceKey.cameraSize: CameraBubbleSize.medium.rawValue,
            PreferenceKey.cameraPlaceX: Double(CameraBubblePlace.bottomLeft.x),
            PreferenceKey.cameraPlaceY: Double(CameraBubblePlace.bottomLeft.y),
            PreferenceKey.textSize: TextSize.standard.rawValue,
            PreferenceKey.appearance: AppearanceMode.system.rawValue,
            PreferenceKey.screenshotTarget: CaptureTarget.area.rawValue,
            PreferenceKey.recordTarget: CaptureTarget.area.rawValue,
            PreferenceKey.replacesSystemScreenshots: true,
            PreferenceKey.videoExportFormat: VideoExportOptions().format.rawValue,
            PreferenceKey.gifFrameRate: VideoExportOptions().gifFrameRate,
            PreferenceKey.gifWidth: VideoExportOptions().gifWidth,
            PreferenceKey.editorTool: EditorStyle().tool.rawValue,
            PreferenceKey.editorColor: Data(),
            PreferenceKey.editorNoteColor: Data(),
            PreferenceKey.editorHighlightColor: Data(),
            PreferenceKey.editorFill: Data(),
            PreferenceKey.editorCustomColors: Data(),
            PreferenceKey.recentCustomColors: Data(),
            PreferenceKey.editorShape: EditorStyle().shape.rawValue,
            PreferenceKey.editorLineDash: EditorStyle().lineDash.rawValue,
            PreferenceKey.editorRedaction: EditorStyle().redaction.rawValue,
            PreferenceKey.editorRedactionAmount: Double(EditorStyle().redactionAmount),
            PreferenceKey.editorSpotlight: Data(),
            PreferenceKey.editorAlignment: EditorStyle().alignment.rawValue,
            PreferenceKey.editorNoteAlignment: EditorStyle().noteAlignment.rawValue,
            PreferenceKey.editorVerticalAlignment: EditorStyle().verticalAlignment.rawValue,
            PreferenceKey.editorPenLine: EditorStyle().penLine.rawValue,
            PreferenceKey.editorCalloutOutline: Data(),
            PreferenceKey.editorObjectStyles: Data(),
            PreferenceKey.newCaptureStyle: Data(),
            PreferenceKey.galleryTileSize: Gallery.defaultTileSize,
            PreferenceKey.captureSubfolder: "",
            PreferenceKey.galleryShowsSidebar: true,
            PreferenceKey.galleryFolderSidebarWidth: 220.0,
            PreferenceKey.editorRecentStickers: "",
            PreferenceKey.appSidebarWidth: 228.0,
        ]
        for action in ShotAction.allCases {
            values[PreferenceKey.hotkey(action)] = action.defaultCombo?.encoded ?? ""
        }
        return values
    }

    let store: UserDefaults

    public init(store: UserDefaults = .standard) {
        self.store = store
    }

    public static func registerDefaults(in store: UserDefaults = .standard) {
        store.register(defaults: defaults)
        let replacing = store.bool(forKey: PreferenceKey.replacesSystemScreenshots)
        var hotkeys: [String: Any] = [:]
        for action in ShotAction.allCases {
            hotkeys[PreferenceKey.hotkey(action)] = action.defaultCombo(replacingSystemScreenshots: replacing)?.encoded ?? ""
        }
        store.register(defaults: hotkeys)
    }

    public static func hasSavedSettings(_ keys: some Sequence<String>) -> Bool {
        let own = Set(defaults.keys).union([PreferenceKey.disabledSystemScreenshots, PreferenceKey.gaveBackTextCaptureKey])
        return keys.contains { own.contains($0) || $0.hasPrefix("hotkey.") }
    }

    public static func resetAll(in store: UserDefaults = .standard) {
        for key in defaults.keys {
            store.removeObject(forKey: key)
        }
        for key in ["editorRecentColors", "editorNoteTextColor", "editorVerticalAlignment", PreferenceKey.editorWidth, PreferenceKey.editorLineWidth] {
            store.removeObject(forKey: key)
        }
    }

    public static func removeTextCapture(in store: UserDefaults = .standard) {
        store.removeObject(forKey: "hotkey.capture-text")
    }

    public static func removeRememberedPanels(in store: UserDefaults = .standard) {
        for key in ["editorShowsLayers", "videoEditorShowsInspector"] {
            store.removeObject(forKey: key)
        }
    }

    public static func removeTranslateTarget(in store: UserDefaults = .standard) {
        store.removeObject(forKey: "translateTarget")
    }

    public static func keepEarlierSelectionAids(saved: [String: Any], in store: UserDefaults = .standard) {
        guard saved[PreferenceKey.keptSelectionAids] == nil else {
            return
        }
        if hasSavedSettings(saved.keys) {
            for key in [PreferenceKey.showMagnifier, PreferenceKey.showCrosshair, PreferenceKey.showSizeLabel] where saved[key] == nil {
                store.set(true, forKey: key)
            }
        }
        store.set(true, forKey: PreferenceKey.keptSelectionAids)
    }

    public static func migrateCaptureActions(in store: UserDefaults = .standard) {
        if let area = store.string(forKey: "hotkey.capture-area") {
            store.set(area, forKey: PreferenceKey.hotkey(.screenshot))
        }
        for key in ["hotkey.capture-area", "hotkey.capture-fullscreen", "hotkey.capture-window", "hotkey.capture-previous",
                    "hotkey.record-fullscreen", "hotkey.record-window", "recordingCountdown"] {
            store.removeObject(forKey: key)
        }
    }

    public static func removeMenuOnlyHotkeys(in store: UserDefaults = .standard) {
        for action in ShotAction.allCases where !action.hasShortcut {
            store.removeObject(forKey: PreferenceKey.hotkey(action))
        }
    }

    public static func remember(_ options: VideoExportOptions, in store: UserDefaults = .standard) {
        store.set(options.format.rawValue, forKey: PreferenceKey.videoExportFormat)
        store.set(options.gifFrameRate, forKey: PreferenceKey.gifFrameRate)
        store.set(options.gifWidth, forKey: PreferenceKey.gifWidth)
    }

    public static func remember(_ style: EditorStyle, in store: UserDefaults = .standard) {
        remember(style, changedFrom: nil, in: store)
    }

    public static func changeEditorStyle(in store: UserDefaults = .standard, _ change: (inout EditorStyle) -> Void) {
        let old = Preferences(store: store).editorStyle
        var style = old
        change(&style)
        remember(style, changedFrom: old, in: store)
    }

    private static func remember(_ style: EditorStyle, changedFrom old: EditorStyle?, in store: UserDefaults) {
        func changed<T: Equatable>(_ value: (EditorStyle) -> T) -> Bool {
            old.map { value($0) != value(style) } ?? true
        }
        if style.tool.isDrawing, changed(\.tool) {
            store.set(style.tool.rawValue, forKey: PreferenceKey.editorTool)
        }
        if changed(\.color) {
            store.set(try? JSONEncoder().encode(style.color), forKey: PreferenceKey.editorColor)
        }
        if changed(\.noteColor) {
            store.set(try? JSONEncoder().encode(style.noteColor), forKey: PreferenceKey.editorNoteColor)
        }
        if changed(\.highlightColor) {
            store.set(try? JSONEncoder().encode(style.highlightColor), forKey: PreferenceKey.editorHighlightColor)
        }
        if changed(\.fill) {
            store.set(style.fill.flatMap { try? JSONEncoder().encode($0) } ?? Data(), forKey: PreferenceKey.editorFill)
        }
        if changed(\.customColors) {
            store.set(try? JSONEncoder().encode(style.customColors), forKey: PreferenceKey.editorCustomColors)
        }
        if changed(\.width) {
            store.set(Double(style.width), forKey: PreferenceKey.editorLineWidth)
        }
        if changed(\.shape) {
            store.set(style.shape.rawValue, forKey: PreferenceKey.editorShape)
        }
        if changed(\.lineDash) {
            store.set(style.lineDash.rawValue, forKey: PreferenceKey.editorLineDash)
        }
        if changed(\.redaction) {
            store.set(style.redaction.rawValue, forKey: PreferenceKey.editorRedaction)
        }
        if changed(\.redactionAmount) {
            store.set(Double(style.redactionAmount), forKey: PreferenceKey.editorRedactionAmount)
        }
        if changed(\.spotlight) {
            store.set(try? JSONEncoder().encode(style.spotlight), forKey: PreferenceKey.editorSpotlight)
        }
        if changed(\.alignment) {
            store.set(style.alignment.rawValue, forKey: PreferenceKey.editorAlignment)
        }
        if changed(\.noteAlignment) {
            store.set(style.noteAlignment.rawValue, forKey: PreferenceKey.editorNoteAlignment)
        }
        if changed(\.verticalAlignment) {
            store.set(style.verticalAlignment.rawValue, forKey: PreferenceKey.editorVerticalAlignment)
        }
        if changed(\.penLine) {
            store.set(style.penLine.rawValue, forKey: PreferenceKey.editorPenLine)
        }
        if changed(\.calloutOutline) {
            store.set(style.calloutOutline.flatMap { try? JSONEncoder().encode($0) } ?? Data(), forKey: PreferenceKey.editorCalloutOutline)
        }
        if changed(\.objectStyles) {
            store.set(try? JSONEncoder().encode(style.objectStyles), forKey: PreferenceKey.editorObjectStyles)
        }
    }

    public static func resetHotkeys(in store: UserDefaults = .standard) {
        for action in ShotAction.allCases {
            store.removeObject(forKey: PreferenceKey.hotkey(action))
        }
    }

    public var playSound: Bool { store.bool(forKey: PreferenceKey.playSound) }
    public var saveFolder: URL { URL(fileURLWithPath: store.string(forKey: PreferenceKey.saveFolder) ?? Self.defaultSaveFolder) }

    public var filePrefix: String { Self.sanitizedPrefix(store.string(forKey: PreferenceKey.filePrefix) ?? "") }

    public static func sanitizedPrefix(_ typed: String) -> String {
        let trimmed = typed.trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: ".")))
        return trimmed.isEmpty ? defaultFilePrefix : trimmed.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
    }

    public var imageFormat: ImageFormat { ImageFormat(rawValue: store.string(forKey: PreferenceKey.imageFormat) ?? "") ?? .png }
    public var downscaleRetina: Bool { store.bool(forKey: PreferenceKey.downscaleRetina) }
    public var saveAfterCapture: Bool { store.bool(forKey: PreferenceKey.saveAfterCapture) }
    public var captureSubfolder: String { store.string(forKey: PreferenceKey.captureSubfolder) ?? "" }
    public var captureFolder: URL { saveAfterCapture ? Gallery.captureFolder(in: saveFolder, subfolder: captureSubfolder) : TemporaryCaptures.folder }
    public var editorSavesOverOriginal: Bool { store.bool(forKey: PreferenceKey.editorSavesOverOriginal) }

    public func isOwnCapture(_ file: URL) -> Bool {
        let folder = file.deletingLastPathComponent().resolvingSymlinksInPath().path
        let root = saveFolder.resolvingSymlinksInPath().path
        return folder == root || folder.hasPrefix(root.hasSuffix("/") ? root : root + "/") || TemporaryCaptures.isTemporary(file)
    }
    public var copyAfterCapture: Bool { store.bool(forKey: PreferenceKey.copyAfterCapture) }
    public var quickAccessAfterCapture: Bool { store.bool(forKey: PreferenceKey.quickAccessAfterCapture) }
    public var openEditorAfterCapture: Bool { store.bool(forKey: PreferenceKey.openEditorAfterCapture) }
    public var captureShowsCursor: Bool { store.bool(forKey: PreferenceKey.captureShowsCursor) }
    public var excludesMenuBar: Bool { store.bool(forKey: PreferenceKey.excludesMenuBar) }
    public var showsMenuBarIcon: Bool { store.bool(forKey: PreferenceKey.showsMenuBarIcon) }
    public var showMagnifier: Bool { store.bool(forKey: PreferenceKey.showMagnifier) }
    public var showCrosshair: Bool { store.bool(forKey: PreferenceKey.showCrosshair) }
    public var browserPageOnly: Bool { store.bool(forKey: PreferenceKey.browserPageOnly) }
    public var showSizeLabel: Bool { store.bool(forKey: PreferenceKey.showSizeLabel) }
    public var windowShadow: Bool { store.bool(forKey: PreferenceKey.windowShadow) }

    public var quickAccessPosition: QuickAccessPosition {
        QuickAccessPosition(rawValue: store.string(forKey: PreferenceKey.quickAccessPosition) ?? "") ?? .left
    }

    public var quickAccessDuration: Double { store.double(forKey: PreferenceKey.quickAccessDuration) }
    public var recordingFPS: Int { store.integer(forKey: PreferenceKey.recordingFPS) }
    public var recordShowsCursor: Bool { store.bool(forKey: PreferenceKey.recordShowsCursor) }
    public var recordShowsClicks: Bool { store.bool(forKey: PreferenceKey.recordShowsClicks) }
    public var recordMicrophone: Bool { store.bool(forKey: PreferenceKey.recordMicrophone) }

    public var microphoneDeviceID: String { store.string(forKey: PreferenceKey.microphoneDeviceID) ?? "" }

    public var recordSystemAudio: Bool { store.bool(forKey: PreferenceKey.recordSystemAudio) }
    public var isolateVoiceover: Bool { store.bool(forKey: PreferenceKey.isolateVoiceover) }
    public var showRecordingBorder: Bool { store.bool(forKey: PreferenceKey.showRecordingBorder) }
    public var copyAfterRecording: Bool { store.bool(forKey: PreferenceKey.copyAfterRecording) }
    public var openEditorAfterRecording: Bool { store.bool(forKey: PreferenceKey.openEditorAfterRecording) }

    public var recordCamera: Bool { store.bool(forKey: PreferenceKey.recordCamera) }
    public var adjustBeforeRecording: Bool { store.bool(forKey: PreferenceKey.adjustBeforeRecording) }

    public var cameraDeviceID: String { store.string(forKey: PreferenceKey.cameraDeviceID) ?? "" }

    public var replacesSystemScreenshots: Bool { store.bool(forKey: PreferenceKey.replacesSystemScreenshots) }
    public var disabledSystemScreenshots: Bool { store.bool(forKey: PreferenceKey.disabledSystemScreenshots) }
    public var gaveBackTextCaptureKey: Bool { store.bool(forKey: PreferenceKey.gaveBackTextCaptureKey) }
    public var gaveBackFullScreenKey: Bool { store.bool(forKey: PreferenceKey.gaveBackFullScreenKey) }

    public var videoExportOptions: VideoExportOptions {
        let defaults = VideoExportOptions()
        let fps = store.integer(forKey: PreferenceKey.gifFrameRate)
        let width = store.integer(forKey: PreferenceKey.gifWidth)
        return VideoExportOptions(
            format: VideoExportFormat(rawValue: store.string(forKey: PreferenceKey.videoExportFormat) ?? "") ?? defaults.format,
            gifFrameRate: VideoExportOptions.gifFrameRates.contains(fps) ? fps : defaults.gifFrameRate,
            gifWidth: VideoExportOptions.gifWidths.contains(width) ? width : defaults.gifWidth
        )
    }

    public var editorStyle: EditorStyle {
        let defaults = EditorStyle()
        func index(_ key: String, in range: Range<Int>, default value: Int) -> Int {
            (store.object(forKey: key) as? Int).flatMap { range.contains($0) ? $0 : nil } ?? value
        }
        func decoded<T: Decodable>(_ key: String, as type: T.Type = T.self) -> T? {
            guard let data = store.data(forKey: key), !data.isEmpty else { return nil }
            do {
                return try JSONDecoder().decode(type, from: data)
            } catch {
                log.error("Couldn't decode \(key, privacy: .public), using the default: \(error.localizedDescription, privacy: .public)")
                return nil
            }
        }
        func colour(_ key: String, default value: RGBA) -> RGBA {
            decoded(key) ?? (store.object(forKey: key) as? Int).flatMap { RGBA.presets.indices.contains($0) ? RGBA.presets[$0] : nil } ?? value
        }
        let legacyTools: [String: EditorTool] = ["rect": .shape, "ellipse": .shape, "pixelate": .redact, "blur": .redact]
        let toolName = store.string(forKey: PreferenceKey.editorTool) ?? ""
        let tool = EditorTool(rawValue: toolName) ?? legacyTools[toolName]
        let legacyWidth = index(PreferenceKey.editorWidth, in: EditorStyle.presetWidths.indices, default: -1)
        let width = if let points = store.object(forKey: PreferenceKey.editorLineWidth) as? Double, points.isFinite {
            EditorStyle.clampedWidth(CGFloat(points))
        } else if legacyWidth >= 0 {
            EditorStyle.presetWidths[legacyWidth]
        } else {
            defaults.width
        }
        return EditorStyle(
            tool: tool.flatMap { $0.isDrawing ? $0 : nil } ?? defaults.tool,
            color: colour(PreferenceKey.editorColor, default: defaults.color),
            noteColor: colour(PreferenceKey.editorNoteColor, default: defaults.noteColor),
            highlightColor: decoded(PreferenceKey.editorHighlightColor) ?? defaults.highlightColor,
            fill: decoded(PreferenceKey.editorFill),
            width: width,
            lineDash: LineDash(rawValue: store.string(forKey: PreferenceKey.editorLineDash) ?? "") ?? defaults.lineDash,
            customColors: decoded(PreferenceKey.editorCustomColors) ?? defaults.customColors,
            shape: store.string(forKey: PreferenceKey.editorShape).flatMap { BoxShape(rawValue: $0 == "rounded" ? "rectangle" : $0) } ?? defaults.shape,
            redaction: Redaction(rawValue: store.string(forKey: PreferenceKey.editorRedaction) ?? "") ?? defaults.redaction,
            redactionAmount: (store.object(forKey: PreferenceKey.editorRedactionAmount) as? Double)
                .flatMap { Redaction.amounts.contains(CGFloat($0)) ? CGFloat($0) : nil } ?? defaults.redactionAmount,
            spotlight: decoded(PreferenceKey.editorSpotlight) ?? defaults.spotlight,
            alignment: TextAlign(rawValue: store.string(forKey: PreferenceKey.editorAlignment) ?? "") ?? defaults.alignment,
            noteAlignment: TextAlign(rawValue: store.string(forKey: PreferenceKey.editorNoteAlignment) ?? "") ?? defaults.noteAlignment,
            verticalAlignment: VerticalTextAlign(rawValue: store.string(forKey: PreferenceKey.editorVerticalAlignment) ?? "") ?? defaults.verticalAlignment,
            penLine: PenLine(rawValue: store.string(forKey: PreferenceKey.editorPenLine) ?? "") ?? defaults.penLine,
            calloutOutline: store.data(forKey: PreferenceKey.editorCalloutOutline).flatMap { $0.isEmpty ? nil : decoded(PreferenceKey.editorCalloutOutline, as: RGBA.self) },
            objectStyles: decoded(PreferenceKey.editorObjectStyles) ?? defaults.objectStyles
        )
    }

    public var newCaptureStyle: CopiedStyle? {
        guard let data = store.data(forKey: PreferenceKey.newCaptureStyle), !data.isEmpty else { return nil }
        do {
            return try JSONDecoder().decode(CopiedStyle.self, from: data)
        } catch {
            log.error("Couldn't decode \(PreferenceKey.newCaptureStyle, privacy: .public), using the default: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    public static func styleNewCaptures(with style: CopiedStyle?, in store: UserDefaults = .standard) {
        store.set(style.flatMap { try? JSONEncoder().encode($0) } ?? Data(), forKey: PreferenceKey.newCaptureStyle)
    }

    public var galleryTileSize: Double {
        Gallery.tileSizes.contains(store.double(forKey: PreferenceKey.galleryTileSize)) ? store.double(forKey: PreferenceKey.galleryTileSize) : Gallery.defaultTileSize
    }


    public var textSize: TextSize {
        TextSize(rawValue: store.string(forKey: PreferenceKey.textSize) ?? "") ?? .standard
    }

    public var appearance: AppearanceMode {
        AppearanceMode(rawValue: store.string(forKey: PreferenceKey.appearance) ?? "") ?? .system
    }

    private static func target(_ raw: String?) -> CaptureTarget {
        raw == "browser" ? .window : CaptureTarget(rawValue: raw ?? "") ?? .area
    }

    public var screenshotTarget: CaptureTarget {
        get { Self.target(store.string(forKey: PreferenceKey.screenshotTarget)) }
        nonmutating set { store.set(newValue.rawValue, forKey: PreferenceKey.screenshotTarget) }
    }

    public var recordTarget: CaptureTarget {
        get { Self.target(store.string(forKey: PreferenceKey.recordTarget)) }
        nonmutating set { store.set(newValue.rawValue, forKey: PreferenceKey.recordTarget) }
    }

    public var cameraSize: CameraBubbleSize {
        CameraBubbleSize(rawValue: store.string(forKey: PreferenceKey.cameraSize) ?? "") ?? .medium
    }

    public var cameraPlace: CameraBubblePlace {
        get { CameraBubblePlace(x: store.double(forKey: PreferenceKey.cameraPlaceX), y: store.double(forKey: PreferenceKey.cameraPlaceY)) }
        nonmutating set {
            store.set(Double(newValue.x), forKey: PreferenceKey.cameraPlaceX)
            store.set(Double(newValue.y), forKey: PreferenceKey.cameraPlaceY)
        }
    }

    public func hotkey(for action: ShotAction) -> KeyCombo? {
        guard action.hasShortcut else {
            return nil
        }
        return KeyCombo(encoded: store.string(forKey: PreferenceKey.hotkey(action)) ?? "")
    }
}
