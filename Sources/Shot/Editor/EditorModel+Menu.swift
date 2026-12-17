import Foundation
import ShotCore

extension EditorModel {
    var selectableIDs: Set<UUID> {
        Set(document.annotations.filter { !$0.isHidden && !$0.isLocked }.map(\.id))
    }

    func menuGroups(for ids: Set<UUID>, on surface: EditorMenu.Surface) -> [[EditorMenuItem]] {
        let marks = document.annotations.filter { ids.contains($0.id) }
        let styled = marks.filter { $0.takesObjectStyle && document.styleKind(of: .annotation($0.id)) != nil }
        return EditorMenu.marks(marks, EditorMenu.Marks(
            surface: surface,
            canArrange: marks.count < document.annotations.count,
            canCopyStyle: marks.count == 1 && !styled.isEmpty,
            canPasteStyle: canPasteStyle && styled.contains { !$0.isLocked }
        ))
    }

    func selectAllMarks() -> Bool {
        let ids = selectableIDs
        guard !ids.isEmpty else {
            return false
        }
        selectLayers(ids)
        return true
    }

    func perform(_ command: EditorMenuCommand, on ids: Set<UUID>, at point: CGPoint? = nil) {
        commitPendingText?()
        if !ids.isEmpty, ids != selectedIDs {
            selectLayers(ids)
        }
        let id = ids.count == 1 ? ids.first : nil
        switch command {
        case .editText: id.map { editTextOnCanvas?($0) }
        case .cropImage: id.map(cropImage)
        case .resetCrop: id.map(resetImageCrop)
        case .liftSubject: id.map(liftSubject)
        case .saveAsSticker: id.map(saveAsSticker)
        case .cut: _ = cutAnnotation()
        case .copy: _ = copySelection()
        case .paste: _ = paste(at: point)
        case .duplicate: duplicateLayers(ids)
        case .delete: deleteLayers(ids)
        case .selectAll: _ = selectAllMarks()
        case let .move(move): moveSelectedLayers(move)
        case .lock: setLocked(true, ids)
        case .unlock: setLocked(false, ids)
        case .hide: setHidden(true, ids)
        case .show: setHidden(false, ids)
        case .copyStyle: id.map { copyStyle(of: .annotation($0)) }
        case .pasteStyle: pasteStyle()
        case .copyImage: Task { await copy() }
        case .addImage: showsImagePicker = true
        case .addSticker: openStickerPicker()
        case .arrange, .zoomToFit, .rename, .editCaption, .splitHere, .deleteClip, .cutSelection: break
        }
    }
}
