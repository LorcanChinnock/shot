import CoreGraphics
import Foundation
import Testing
@testable import ShotCore

private let content = CGRect(x: 0, y: 0, width: 200, height: 100)
private let frame = CGRect(x: 10, y: 10, width: 100, height: 50)
private let image = UUID()

@Test(arguments: [(EditorTool.arrow, EditorTool.arrow), (.select, .select), (.crop, .select)])
func theCropToolGoesBackToTheToolBeforeItOrToSelect(previous: EditorTool, restored: EditorTool) {
    #expect(CropEditing.toolBefore(taking: previous) == restored)
}

@Test func cropStartsOnAnImageThenTheFrameThenAllTheContent() {
    let bounds = CGRect(x: 5, y: 5, width: 20, height: 20)
    #expect(CropEditing.startingDraft(imageBounds: bounds, frameCrop: frame, contentRect: content, holding: .free) == bounds)
    #expect(CropEditing.startingDraft(imageBounds: nil, frameCrop: frame, contentRect: content, holding: .free) == frame)
    #expect(CropEditing.startingDraft(imageBounds: nil, frameCrop: nil, contentRect: content, holding: .free) == content)
}

@Test func cropStartsAtTheRememberedShape() {
    let picture = CGRect(x: 0, y: 0, width: 1908, height: 1250)
    let started = CropEditing.startingDraft(imageBounds: nil, frameCrop: nil, contentRect: picture, holding: .sixteenNine)
    #expect(started.width == 1908)
    #expect(started.height == 1073)
    #expect(picture.contains(started))
}

@Test func aDraftAlreadyOfTheShapeIsLeftAsItIs() {
    let cropped = CGRect(x: 0, y: 88, width: 1908, height: 1073)
    #expect(CropEditing.draft(cropped, holding: .sixteenNine) == cropped)
    #expect(CropEditing.outcome(draft: CropEditing.startingDraft(imageBounds: nil, frameCrop: cropped, contentRect: content, holding: .sixteenNine), image: nil, frameCrop: cropped, contentRect: content, isFrameCropHidden: false) == .nothing)
}

@Test func aCropChangesTheImageOrTheFrameOnlyWhenTheDraftMovesOrTheCropIsHidden() {
    let picture = CGRect(x: 0, y: 0, width: 50, height: 50)
    let changed = CGRect(x: 20, y: 20, width: 60, height: 40)
    let half = CGRect(x: 0, y: 0, width: 25, height: 50)
    let rounding = CGRect(x: 10.2, y: 10.2, width: 99.6, height: 49.6)
    let cases: [(draft: CGRect, image: (id: UUID, bounds: CGRect?)?, frameCrop: CGRect?, hidden: Bool, expected: CropEditing.Outcome)] = [
        (frame, nil, frame, false, .nothing),
        (content, nil, nil, false, .nothing),
        (changed, nil, frame, false, .cropFrame(changed)),
        (rounding, nil, frame, false, .nothing),
        (frame, nil, frame, true, .cropFrame(frame)),
        (half, (image, picture), frame, false, .cropImage(image, half)),
        (picture, (image, picture), frame, true, .nothing),
        (frame, (image, nil), nil, false, .nothing),
    ]
    for (index, test) in cases.enumerated() {
        let outcome = CropEditing.outcome(draft: test.draft, image: test.image, frameCrop: test.frameCrop, contentRect: content, isFrameCropHidden: test.hidden)
        #expect(outcome == test.expected, "case \(index)")
    }
}

@Test func aShapeFitsTheLargestCropInsideTheDraft() {
    let fitted = CropEditing.draft(CGRect(x: 0, y: 0, width: 200, height: 100), holding: .square)
    #expect(fitted.width == fitted.height)
    #expect(fitted.height == 100)
    #expect(CGRect(x: 0, y: 0, width: 200, height: 100).contains(fitted))
    #expect(CropEditing.draft(frame, holding: .free) == frame)
}

@Test func resetIsOfferedWhileTheDraftIsNotAllOfTheImageOrContentOrAFrameCropIsSet() {
    let full = CGRect(x: 0, y: 0, width: 50, height: 50)
    let cases: [(draft: CGRect?, fullRect: CGRect?, hasFrameCrop: Bool, offered: Bool)] = [
        (content, nil, true, false),
        (frame, nil, false, true),
        (nil, nil, true, true),
        (nil, nil, false, false),
        (full, full, true, false),
        (CGRect(x: 0, y: 0, width: 10, height: 10), full, false, true),
        (nil, full, true, false),
    ]
    for (index, test) in cases.enumerated() {
        #expect(CropEditing.canReset(draft: test.draft, fullRect: test.fullRect, contentRect: content, hasFrameCrop: test.hasFrameCrop) == test.offered, "case \(index)")
    }
}
