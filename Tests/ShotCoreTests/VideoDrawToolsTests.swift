import Testing
@testable import ShotCore

@Test func videoDrawToolsListTheDrawingToolsThenAddImageAndStickerThenCrop() {
    #expect(Array(VideoDrawTools.drawing.suffix(2)) == [.addImage, .addSticker])
    #expect(VideoDrawTools.afterDivider == [.cropVideo])
}

@Test func videoDrawToolsMatchTheImageEditorsGroup() {
    let tools = VideoDrawTools.all.compactMap { button -> EditorTool? in
        if case let .tool(tool) = button { tool } else { nil }
    }
    #expect(tools == EditorToolbarLayout.drawingTools)
    #expect(!tools.contains(.crop))
    #expect(!tools.contains(.hand))
}

@Test func videoDrawToolsShowOnlyCropsKey() {
    #expect(VideoDrawTools.key(for: .cropVideo) == "C")
    for button in VideoDrawTools.drawing {
        #expect(VideoDrawTools.key(for: button) == nil)
    }
}

@Test func videoDrawToolsSelectCropWhileCropping() {
    #expect(VideoDrawTools.selected(tool: nil, cropping: true) == .cropVideo)
    #expect(VideoDrawTools.selected(tool: .arrow, cropping: true) == .cropVideo)
    #expect(VideoDrawTools.selected(tool: .arrow, cropping: false) == .tool(.arrow))
    #expect(VideoDrawTools.selected(tool: .hand, cropping: false) == nil)
    #expect(VideoDrawTools.selected(tool: nil, cropping: false) == nil)
}
