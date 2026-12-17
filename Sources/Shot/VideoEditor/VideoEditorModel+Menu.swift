import Foundation
import ShotCore

extension VideoEditorModel {
    func canArrange(_ id: UUID?) -> Bool {
        guard let id, let track = project.tracks.firstIndex(where: { $0.id == project.trackID(of: id) }), project.stackedTrackIndices.contains(track) else {
            return false
        }
        return project.moving(clip: id, .forward) != nil || project.moving(clip: id, .backward) != nil
    }

    private func menuItem(for id: UUID?, at time: Double?) -> EditorMenu.TimelineItem {
        var item = EditorMenu.TimelineItem()
        item.hasSelection = time.map { selection?.contains($0) == true } ?? false
        guard let id, !isExporting else {
            return item
        }
        let annotation = project.annotationClip(id)
        let track = project.tracks.first { $0.id == project.trackID(of: id) }
        let takesStyle = annotation.map { $0.annotation.styleKind != nil }
            ?? project.clip(id).map { $0.size.width > 0 && $0.size.height > 0 } ?? false
        item.isAnnotation = annotation != nil
        item.isCaption = track?.isCaptions == true
        item.canSplit = track?.isLocked == false && time.map { project.splitting(at: $0) != nil } == true
        item.canDelete = track?.isLocked == false && project.deleting(clip: id) != nil
        item.canArrange = canArrange(id)
        item.canCopyStyle = takesStyle
        item.canPasteStyle = takesStyle && StyleClipboard.copied != nil
        return item
    }

    func timelineMenuGroups(for id: UUID?, at time: Double) -> [[EditorMenuItem]] {
        EditorMenu.timeline(menuItem(for: id, at: time))
    }

    func previewMenuGroups(for id: UUID) -> [[EditorMenuItem]] {
        let editsText = project.annotationClip(id).map { $0.annotation.takesTyping } ?? false
        return EditorMenu.preview(editsText: editsText, menuItem(for: id, at: nil))
    }

    func perform(_ command: EditorMenuCommand, on id: UUID?, at time: Double? = nil) {
        commitPendingText?()
        switch command {
        case .deleteClip, .delete: _ = deleteSelectedClip()
        case .splitHere: split(at: time)
        case .cutSelection: _ = cutSelection()
        case let .move(move): _ = moveSelectedClip(move)
        case .copyStyle: copyStyle()
        case .pasteStyle: pasteStyle()
        case .editText, .rename, .editCaption, .cropImage, .resetCrop, .liftSubject, .saveAsSticker, .cut, .copy, .paste, .duplicate,
             .selectAll, .arrange, .lock, .unlock, .hide, .show, .copyImage, .addImage, .addSticker, .zoomToFit:
            break
        }
    }
}
