import AppKit
import ShotCore
import SwiftUI
import UniformTypeIdentifiers

struct GalleryRootView: View {
    let model: GalleryModel
    @FocusState private var searchFocused: Bool
    private let mainWindow = MainWindowNavigation.shared

    private var showsResults: Bool { mainWindow.content == .results }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let sidebarButtonEnd = GlassWindow.trafficLightsWidth + 34

    var body: some View {
        let previewing = model.previewing != nil
        ZStack {
            browser
                .opacity(previewing ? 0 : 1)
                .allowsHitTesting(!previewing)
                .accessibilityHidden(previewing)
            if previewing {
                GalleryPreviewView(model: model)
            }
        }
        .sheet(isPresented: Bindable(model).showsMakeRoom) {
            MakeRoomSheet(model: model)
        }
        .sheet(item: Binding(get: { model.showsMakeRoom ? nil : model.trashRequest }, set: { model.trashRequest = $0 })) { request in
            TrashConfirmation(model: model, request: request)
        }
        .onChange(of: model.searchFocusRequest) {
            searchFocused = true
        }
        .onChange(of: model.searchBlurRequest) {
            searchFocused = false
        }
        .background {
            if model.isSearching {
                SettingsMatchProbe(query: model.query) { mainWindow.settingsMatch = $0 }
            }
        }
    }

    private var browser: some View {
        HStack(spacing: 0) {
            if sidebarShown {
                GallerySidebar(model: model)
                    .padding(.top, GlassWindow.titlebarHeight)
                    .frame(width: model.sidebarWidth)
                    .frame(maxHeight: .infinity)
                    .background { SidebarMaterial() }
                    .overlay(alignment: .trailing) {
                        Theme.separator.frame(width: 1)
                    }
                    .overlay(alignment: .trailing) {
                        PanelResizeHandle(width: Bindable(model).sidebarWidth, range: GalleryModel.sidebarWidths, defaultWidth: GalleryModel.defaultSidebarWidth) {
                            setSidebar(shown: false)
                        }
                        .offset(x: 4)
                    }
                    .transition(reduceMotion ? .opacity : .move(edge: .leading))
                    .zIndex(1)
            }
            VStack(spacing: 0) {
                header
                content
                    .overlay(alignment: .bottom) {
                        GallerySelectionBar(model: model)
                            .padding(.bottom, 20)
                            .padding(.horizontal, 16)
                    }
            }
        }
        .overlay(alignment: .topLeading) {
            sidebarToggle
                .frame(height: GlassWindow.titlebarHeight)
                .padding(.leading, GlassWindow.trafficLightsWidth)
        }
    }

    private var sidebarShown: Bool {
        mainWindow.showsSidebar(wanted: model.showsSidebar, width: model.sidebarWidth)
    }

    private func setSidebar(shown: Bool) {
        withAnimation(Motion.animation(.panelArrive, reduceMotion: reduceMotion)) {
            if !mainWindow.sidebarFits(width: model.sidebarWidth) {
                mainWindow.revealsSidebar = shown
            } else {
                model.showsSidebar = shown
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            if showsResults {
                Text("Results for “\(model.query.trimmingCharacters(in: .whitespacesAndNewlines))”")
                    .font(.scaled(15, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .accessibilityAddTraits(.isHeader)
                    .allowsHitTesting(false)
            } else {
                GalleryHeading(model: model)
            }
            Spacer(minLength: 8)
            searchField
            sortMenu
            HStack(spacing: 6) {
                Image(systemName: "square")
                    .font(.scaled(10, weight: .medium))
                    .accessibilityHidden(true)
                ThemeSlider(value: Bindable(model).tileSize, range: Gallery.tileSizes, width: 70, defaultValue: Gallery.defaultTileSize)
                    .themeTip("Thumbnail size (⌘+ and ⌘−)")
                    .accessibilityLabel(Text("Thumbnail size"))
                Image(systemName: "square")
                    .font(.scaled(14, weight: .medium))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
        }
        .padding(.leading, sidebarShown ? 22 : Self.sidebarButtonEnd)
        .padding(.trailing, 16)
        .frame(minWidth: 0, maxWidth: .infinity)
        .frame(height: GlassWindow.titlebarHeight)
        .overlay(alignment: .bottom) {
            Theme.separator.frame(height: 1)
        }
    }

    private var sidebarTip: LocalizedStringResource {
        if sidebarShown {
            return "Hide sidebar"
        }
        return "Show sidebar"
    }

    private var sidebarToggle: some View {
        Button {
            setSidebar(shown: !sidebarShown)
        } label: {
            Image(systemName: "sidebar.left")
                .font(.scaled(13, weight: .medium))
        }
        .buttonStyle(ThemeButtonStyle(.toolbar))
        .themeTip(sidebarTip)
        .accessibilityLabel(Text("Sidebar"))
        .accessibilityAddTraits(sidebarShown ? .isSelected : [])
    }

    private var searchField: some View {
        ThemeSearchField(prompt: "Search captures and settings", text: Bindable(model).query, focus: $searchFocused,
                         tip: "Search settings, and captures by name or text (⌘F)")
            .frame(minWidth: 120, idealWidth: 290, maxWidth: 290, minHeight: 28, maxHeight: 28)
    }

    private var sortMenu: some View {
        ThemePopUp(title: "Sort", entries: GallerySort.allCases.map { sort in
            .item(sort.title, selected: sort == model.sort) { model.sort = sort }
        }, value: model.sort.title)
        .themeTip("Sort")
    }

    @ViewBuilder
    private var content: some View {
        if showsResults {
            ScrollView {
                MainWindowResults()
                    .padding(.horizontal, 22)
                    .padding(.vertical, 18)
                    .padding(.trailing, SystemScroller.shared.overlayRoom)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else if model.hasLoaded, model.items.isEmpty {
            GalleryEmptyLibrary(model: model)
        } else if model.sections.isEmpty {
            emptyState
                .padding(.horizontal, 15)
        } else {
            GalleryGrid(model: model)
                .padding(.horizontal, 15)
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        Group {
            if !model.hasLoaded {
                ProgressView().controlSize(.small)
            } else if let shown = model.shownFolder, !model.items.contains(where: { $0.folder == shown }) {
                EmptyState(symbol: "folder", title: "This folder is empty", message: "Drag captures onto this folder in the sidebar, or use Move to in a capture's menu. Captures in the folders inside it show when you open them.")
            } else {
                EmptyState(symbol: "magnifyingglass", title: "Nothing matches", message: "Try another search, or show All.")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct GalleryGrid: View {
    static let spacing: CGFloat = 16
    static let barClearance: CGFloat = 64
    static let margin: CGFloat = 8
    private static let overscan: CGFloat = 400
    private static let staleScrollReportWindowAfterZoom: TimeInterval = 0.3

    let model: GalleryModel
    @State private var position = ScrollPosition()
    @AccessibilityFocusState private var voiceOverTile: URL?
    @State private var built: Range<CGFloat> = 0..<(overscan * 3)
    @State private var captionHeight: CGFloat = 26
    @State private var headerHeight: CGFloat = 20
    @State private var pointer = HoverPoint()

    var body: some View {
        GeometryReader { geometry in
            let available = geometry.size.width - Theme.groupInset * 2 - SystemScroller.shared.width
            let (layout, cell, columns) = layout(tileSize: model.tileSize, available: available)
            ScrollView {
                ZStack(alignment: .topLeading) {
                    ForEach(placed(layout.blocks(in: built), cell: cell)) { place in
                        switch place {
                        case let .header(section, top):
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(section.title)
                                    .font(.scaled(13, weight: .bold))
                                    .foregroundStyle(Theme.ink)
                                    .accessibilityAddTraits(.isHeader)
                                Text(section.items.count, format: .number)
                                    .font(.scaled(12, tabular: true))
                                    .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
                                Spacer()
                            }
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
                            .offset(y: top)
                        case let .tile(item, x, y):
                            GalleryTile(item: item, model: model, slot: model.thumbnails.slot(for: item), width: cell,
                                        selected: model.selection.contains(item.url), selectionActive: !model.selection.isEmpty,
                                        tagging: model.taggingItem == item.url, tag: model.tags[item.url]?.first,
                                        detail: Gallery.tileDetail(for: item, sort: model.sort))
                                .equatable()
                                .modifier(ArrivalPop(arrives: model.arrivals.contains(item.url)))
                                .accessibilityFocused($voiceOverTile, equals: item.url)
                                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { captionHeight = $0 - GalleryTile.thumbnailHeight(width: cell) }
                                .offset(x: x, y: y)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .frame(height: layout.height, alignment: .top)
                .padding(.leading, Theme.groupInset)
                .padding(.trailing, Theme.groupInset + SystemScroller.shared.overlayRoom)
                .padding(.top, Self.margin)
                .padding(.bottom, Self.margin + Self.barClearance)
                .background {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { model.clearSelection() }
                }
            }
            .scrollPosition($position)
            .onContinuousHover { phase in
                switch phase {
                case let .active(location): pointer.location = location
                case .ended: pointer.location = nil
                }
            }
            .onChange(of: model.tileSize) { old, new in
                keepTileUnderPointer(from: old, to: new, available: available)
            }
            .onScrollGeometryChange(for: CGRect.self) { $0.visibleRect } action: { _, visible in
                model.viewport = visible
                if Date.now.timeIntervalSince(pointer.zoomedAt) > Self.staleScrollReportWindowAfterZoom {
                    pointer.top = visible.minY
                }
                let lower = ((visible.minY - Self.margin - Self.overscan) / Self.overscan).rounded(.down) * Self.overscan
                let upper = ((visible.maxY - Self.margin + Self.overscan) / Self.overscan).rounded(.up) * Self.overscan
                if built != lower..<upper {
                    built = lower..<upper
                }
            }
            .background { LeadScroller(model: model, layout: layout, position: $position) }
            .background { VoiceOverFollower(model: model, focus: $voiceOverTile) }
            .onChange(of: columns, initial: true) {
                model.columns = columns
            }
        }
        .clipped()
    }

    private func layout(tileSize: Double, available: CGFloat) -> (GalleryGridLayout, cell: CGFloat, columns: Int) {
        let (columns, cellWidth) = Gallery.grid(available: available, tileSize: tileSize, spacing: Self.spacing)
        let cell = CGFloat(cellWidth)
        let layout = GalleryGridLayout(sectionSizes: model.sections.map(\.items.count), titled: model.sections.contains { !$0.title.isEmpty },
                                       columns: columns, rowHeight: GalleryTile.thumbnailHeight(width: cell) + captionHeight,
                                       headerHeight: headerHeight, spacing: Self.spacing)
        return (layout, cell, columns)
    }

    private func keepTileUnderPointer(from old: Double, to new: Double, available: CGFloat) {
        guard let point = pointer.location else {
            return
        }
        let (before, oldCell, _) = layout(tileSize: old, available: available)
        let (after, _, _) = layout(tileSize: new, available: available)
        let y = pointer.top + point.y - Self.margin
        let column = Int(((point.x - Theme.groupInset) / (oldCell + Self.spacing)).rounded(.down))
        guard let index = before.item(at: y, column: column), let was = before.rowSpan(ofItem: index), let now = after.rowSpan(ofItem: index) else {
            return
        }
        let fraction = (y - was.lowerBound) / max(was.upperBound - was.lowerBound, 1)
        let target = now.lowerBound + fraction * (now.upperBound - now.lowerBound)
        let top = max(0, target + Self.margin - point.y)
        pointer.top = top
        pointer.zoomedAt = .now
        position.scrollTo(y: top)
    }

    private func placed(_ blocks: [GalleryGridLayout.Block], cell: CGFloat) -> [Placed] {
        blocks.flatMap { block -> [Placed] in
            let section = model.sections[block.section]
            guard let items = block.items else {
                return [.header(section, top: block.top)]
            }
            return items.map { index in
                .tile(section.items[index], x: CGFloat(index - items.lowerBound) * (cell + Self.spacing), y: block.top)
            }
        }
    }

    private enum Placed: Identifiable {
        case header(GallerySection, top: CGFloat)
        case tile(GalleryItem, x: CGFloat, y: CGFloat)

        var id: String {
            switch self {
            case let .header(section, _): "header " + section.title
            case let .tile(item, _, _): item.url.path
            }
        }
    }
}

private struct ArrivalPop: ViewModifier {
    let arrives: Bool
    @State private var landed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var popping: Bool { arrives && !landed && !reduceMotion }

    func body(content: Content) -> some View {
        content
            .scaleEffect(popping ? 0.6 : 1)
            .opacity(popping ? 0 : 1)
            .onAppear {
                guard arrives, !landed else {
                    return
                }
                withAnimation(Motion.animation(.gridShuffle, reduceMotion: reduceMotion)) {
                    landed = true
                }
            }
    }
}

private struct GalleryHeading: View {
    let model: GalleryModel

    private var countText: Text {
        let count = model.counts.count(of: model.source)
        return model.isSearching ? Text("\(model.visible.count) of \(count)") : Text("\(count) items")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: title)
                .font(.scaled(15, weight: .bold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .truncationMode(.middle)
            countText
                .font(.scaled(11, tabular: true))
                .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var title: String {
        switch model.source {
        case let .library(filter): filter.libraryTitle
        case let .folder(path): path.isEmpty ? model.rootName : Gallery.folderLeaf(of: path)
        case let .tag(name): name
        }
    }
}

private struct GallerySelectionBar: View {
    let model: GalleryModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let summary = Gallery.SelectionSummary(model.selectedItems)
        ZStack {
            if summary.count > 0 {
                GallerySelectionBarContent(model: model, summary: summary, folders: model.folders, rootName: model.rootName)
                    .equatable()
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(Motion.animation(.panelArrive, reduceMotion: reduceMotion), value: summary.count == 0)
    }
}

private struct GallerySelectionBarContent: View, Equatable {
    let model: GalleryModel
    let summary: Gallery.SelectionSummary
    let folders: [String]
    let rootName: String
    @State private var tagging = false

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.summary == rhs.summary && lhs.folders == rhs.folders && lhs.rootName == rhs.rootName
    }

    var body: some View {
        HStack(spacing: 6) {
            Text("\(summary.count) selected")
                .font(.scaled(13, weight: .semibold, tabular: true))
                .foregroundStyle(Theme.ink)
                .padding(.trailing, 6)
                .lineLimit(1)
            Button("Edit") { model.edit(model.selectedItems) }
                .buttonStyle(ThemeButtonStyle(.toolbar))
                .disabled(!summary.canEdit)
                .themeTip("Open in the editor (Return)")
            ThemeDropdown(title: "Move to", entries: moveEntries) {
                Text("Move to…")
            }
            .buttonStyle(ThemeButtonStyle(.toolbar))
            Button("Tag") { tagging = true }
                .buttonStyle(ThemeButtonStyle(.toolbar))
                .popover(isPresented: $tagging, arrowEdge: .top) {
                    GalleryTagPopover(model: model, targets: model.selectedItems.map(\.url))
                }
                .returnsKeyboardToCaptures(closing: tagging)
            Button("Show in Finder") { model.reveal(model.selectedItems) }
                .buttonStyle(ThemeButtonStyle(.toolbar))
                .themeTip("Show in Finder (⌘R)")
            if !summary.singleItemActions.isEmpty {
                ThemeDropdown(title: "More", entries: moreEntries) {
                    Image(systemName: "ellipsis")
                        .font(.scaled(13, weight: .semibold))
                }
                .buttonStyle(ThemeButtonStyle(.toolbar))
                .themeTip("More actions for this capture")
                .accessibilityLabel(Text("More"))
            }
            Button {
                model.askToTrash(model.selectedItems)
            } label: {
                Image(systemName: "trash")
                    .font(.scaled(13, weight: .medium))
                    .foregroundStyle(Theme.destructiveText)
            }
            .buttonStyle(ThemeButtonStyle(.toolbar))
            .themeTip("Move to the Trash (⌘⌫)")
            .accessibilityLabel(Text("Move to Trash"))
            Button("Copy") { model.copy(model.selectedItems) }
                .buttonStyle(ThemeButtonStyle(.main))
                .themeTip("Copy (⌘C)")
        }
        .padding(.vertical, 6)
        .padding(.leading, 14)
        .padding(.trailing, 6)
        .fixedSize()
        .depth(.float, fill: Theme.group, radius: Theme.Radius.panel)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Selection"))
    }

    private var moreEntries: [ThemeMenuEntry] {
        summary.singleItemActions.map { action in
            switch action {
            case .rename:
                .item("Rename…", symbol: "pencil") { model.selectedItems.first.map(model.rename) }
            case .pin:
                .item("Pin to Screen", symbol: "pin") { model.selectedItems.first.map { PinController.shared.pin($0.url) } }
            case .exportGIF:
                .item("Export GIF", symbol: "photo.stack") { model.selectedItems.first.map(model.exportGIF) }
            }
        }
    }

    private var moveEntries: [ThemeMenuEntry] {
        var entries: [ThemeMenuEntry] = ([""] + folders).map { path in
            let title = path.isEmpty ? rootName : path.replacingOccurrences(of: "/", with: " › ")
            return .item(title, symbol: "folder", enabled: path != summary.sharedFolder) { [model] in model.move(model.selectedItems, to: path) }
        }
        entries.append(.divider)
        entries.append(.item("New Folder…", symbol: "folder.badge.plus") { [model] in model.newFolder(moving: model.selectedItems) })
        return entries
    }
}

private struct VoiceOverFollower: View {
    let model: GalleryModel
    var focus: AccessibilityFocusState<URL?>.Binding
    @State private var pace = VoiceOverPace()
    @State private var pendingMove: Task<Void, Never>?

    var body: some View {
        Color.clear.onChange(of: model.lead) {
            pendingMove?.cancel()
            guard NSWorkspace.shared.isVoiceOverEnabled, let lead = model.lead else {
                return
            }
            let nextMove = pace.nextMove(after: .now)
            pendingMove = Task { @MainActor in
                try? await Task.sleep(until: nextMove, clock: .continuous)
                guard !Task.isCancelled else {
                    return
                }
                pace.moved(at: .now)
                focus.wrappedValue = lead
            }
        }
    }
}

private final class HoverPoint {
    var location: CGPoint?
    var top: CGFloat = 0
    var zoomedAt = Date.distantPast
}

private struct LeadScroller: View {
    let model: GalleryModel
    let layout: GalleryGridLayout
    @Binding var position: ScrollPosition

    var body: some View {
        Color.clear.onChange(of: model.lead) {
            guard let lead = model.lead, let index = model.visible.firstIndex(where: { $0.url == lead }), let row = layout.rowSpan(ofItem: index) else {
                return
            }
            let top = row.lowerBound + GalleryGrid.margin, bottom = row.upperBound + GalleryGrid.margin
            let view = model.viewport
            if top < view.minY {
                position.scrollTo(y: top)
            } else if bottom > view.maxY - GalleryGrid.barClearance {
                position.scrollTo(y: bottom - view.height + GalleryGrid.barClearance)
            }
        }
    }
}

private struct GalleryTile: View, Equatable {
    let item: GalleryItem
    let model: GalleryModel
    let slot: ThumbnailStore.Slot
    let width: CGFloat
    let selected: Bool
    let selectionActive: Bool
    let tagging: Bool
    let tag: String?
    let detail: String
    @State private var hovering = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    nonisolated static func == (lhs: GalleryTile, rhs: GalleryTile) -> Bool {
        lhs.item == rhs.item && lhs.model === rhs.model && lhs.slot === rhs.slot && lhs.width == rhs.width
            && lhs.selected == rhs.selected && lhs.selectionActive == rhs.selectionActive && lhs.tagging == rhs.tagging
            && lhs.tag == rhs.tag && lhs.detail == rhs.detail
    }

    private var thumbnail: Thumbnail? { slot.thumbnail }
    private var height: CGFloat { Self.thumbnailHeight(width: width) }

    static func thumbnailHeight(width: CGFloat) -> CGFloat {
        (width * 0.75).rounded()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.group, style: .circular)
        VStack(alignment: .leading, spacing: 7) {
            ZStack {
                if let thumbnail {
                    let whole = ThumbnailFit.showsWhole(thumbnail.image.size, in: CGSize(width: width, height: height))
                    Image(nsImage: thumbnail.image)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: whole ? .fit : .fill)
                        .frame(width: width, height: height)
                        .clipped()
                } else {
                    Image(systemName: item.kind == .video ? "film" : "photo")
                        .font(.scaled(22, weight: .medium))
                        .foregroundStyle(Theme.tertiaryText)
                }
                badge
                if selected || hovering || selectionActive {
                    SelectionCheckbox(checked: selected) {
                        model.click(item, command: true, shift: false)
                    }
                    .padding(4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .transition(.opacity)
                }
                if hovering, item.kind.isEditable {
                    CornerButton(symbol: item.kind == .video ? "scissors" : "pencil", help: item.kind == .video ? "Edit video" : "Annotate") {
                        model.edit([item])
                    }
                    .padding(7)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .transition(.opacity)
                }
            }
            .frame(width: width, height: height)
            .background(Theme.well)
            .clipShape(shape)
            .overlay {
                if selected {
                    shape.inset(by: -1.25).stroke(Theme.selection, lineWidth: 2.5)
                    shape.inset(by: -3.5).stroke(Theme.selection.opacity(0.2), lineWidth: 2)
                } else {
                    Color.clear.inkBorder(shape, width: 1, color: Theme.hairline)
                }
            }
            .shadow(color: selected ? .clear : Color(light: .black.opacity(0.06), dark: .black.opacity(0.3)), radius: 1.5, y: 1)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.name)
                    .font(.scaled(12.5, weight: .medium))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .truncationMode(FileNaming.endsWithTimestamp(item.name) ? .head : .middle)
                HStack(spacing: 5) {
                    if let tag {
                        TagDot(tag: tag, size: 7)
                    }
                    Text(verbatim: detail)
                        .lineLimit(1)
                }
                .font(.scaled(11, tabular: true))
                .foregroundStyle(ContrastAware(standard: Theme.tertiaryText, increased: Theme.ink))
            }
            .padding(.horizontal, 2)
        }
        .frame(width: width)
        .contentShape(Rectangle())
        .onHover { inside in
            withAnimation(.easeOut(duration: 0.12)) {
                hovering = inside
            }
        }
        .onTapGesture {
            let event = NSApp.currentEvent
            if NSApp.keyWindow?.firstResponder is NSText {
                model.searchBlurRequest += 1
            }
            if event?.clickCount == 2 {
                model.edit([item])
                return
            }
            let flags = event?.modifierFlags ?? NSEvent.modifierFlags
            model.click(item, command: flags.contains(.command), shift: flags.contains(.shift))
        }
        .onDrag {
            model.dragged = model.targets(for: item).map(\.url)
            return NSItemProvider(contentsOf: item.url) ?? NSItemProvider()
        }
        .contextMenu { GalleryTileMenu(model: model, item: item) }
        .popover(isPresented: Binding(get: { tagging }, set: { if !$0 { model.taggingItem = nil } }), arrowEdge: .bottom) {
            GalleryTagPopover(model: model, targets: model.taggingTargets)
        }
        .returnsKeyboardToCaptures(closing: tagging)
        .task(id: item) {
            await model.thumbnails.load(item)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(item.name))
        .accessibilityValue(Text(verbatim: spokenDetail))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction {
            model.click(item, command: false, shift: false)
        }
        .accessibilityAction(named: Text(selected ? "Deselect" : "Select")) {
            model.click(item, command: true, shift: false)
        }
        .accessibilityAction(named: Text(item.kind == .video ? "Edit video" : "Annotate")) {
            model.edit([item])
        }
    }

    private var spokenDetail: String {
        var parts = [tag, detail].compactMap(\.self)
        if item.kind == .video, let length = thumbnail?.duration.map(Gallery.duration) {
            parts.append(length)
        }
        return parts.joined(separator: ", ")
    }

    @ViewBuilder
    private var badge: some View {
        let text: String? = switch item.kind {
        case .video: thumbnail?.duration.map(Gallery.duration)
        case .gif: "GIF"
        case .image: nil
        }
        if let text {
            Text(verbatim: text)
                .font(.scaled(10.5, weight: .bold, design: .monospaced, tabular: true))
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(Color(hex: 0x16161A).opacity(reduceTransparency ? 1 : 0.78), in: RoundedRectangle(cornerRadius: Theme.Radius.tiny, style: .circular))
                .padding(7)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
    }
}

private struct GalleryTileMenu: View {
    let model: GalleryModel
    let item: GalleryItem

    var body: some View {
        let targets = model.targets(for: item)
        if Gallery.canEdit(targets, hasProject: GalleryModel.hasProject) {
            Button(targets.count == 1 ? (item.kind == .image ? "Annotate" : "Edit Video") : "Edit") { model.edit(targets) }
        }
        if targets.count == 1, item.kind == .video {
            Button("Export GIF") { model.exportGIF(item) }
        }
        Divider()
        Button("Copy") { model.copy(targets) }
        Button("Preview") { model.preview(item) }
        if targets.count == 1, item.kind == .image {
            Button("Pin to Screen") { PinController.shared.pin(item.url) }
        }
        if targets.count == 1 {
            Button("Rename…") { model.rename(item) }
        }
        Menu("Move to") {
            ForEach([""] + model.folders, id: \.self) { path in
                Button(path.isEmpty ? model.rootName : path.replacingOccurrences(of: "/", with: " › ")) { model.move(targets, to: path) }
                    .disabled(targets.allSatisfy { $0.folder == path })
            }
            Divider()
            Button("New Folder…") { model.newFolder(moving: targets) }
        }
        Button("Tag…") { model.startTagging(item) }
        Button("Show in Finder") { model.reveal(targets) }
        Divider()
        Button("Move to Trash") { model.askToTrash(targets) }
    }
}

private struct SelectionCheckbox: View {
    let checked: Bool
    let action: () -> Void
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Button(action: action) {
            ZStack {
                if checked {
                    Circle().fill(Theme.selection)
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(.white)
                } else {
                    Circle().fill(.white.opacity(contrast == .increased ? 1 : 0.85))
                    Circle().strokeBorder(Color(hex: 0x16161A).opacity(contrast == .increased ? 0.7 : 0.25), lineWidth: 1)
                }
            }
            .frame(width: 20, height: 20)
            .overlay {
                Circle().strokeBorder(.white, lineWidth: 2).padding(-2)
            }
            .frame(width: 28, height: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .themeTip(checked ? "Deselect (⌘-click)" : "Select (⌘-click)")
        .accessibilityLabel(Text("Select"))
        .accessibilityAddTraits(checked ? .isSelected : [])
    }
}

extension View {
    func returnsKeyboardToCaptures(closing popoverIsOpen: Bool) -> some View {
        onChange(of: popoverIsOpen) {
            if !popoverIsOpen, let window = MainWindowController.window, let editor = window.firstResponder as? NSText, !editor.holdsCurrentClick {
                window.makeFirstResponder(nil)
            }
        }
    }
}

private extension NSText {
    var holdsCurrentClick: Bool {
        guard let event = NSApp.currentEvent, [.leftMouseDown, .leftMouseUp].contains(event.type), event.window === window else {
            return false
        }
        let field = superview ?? self
        return field.convert(field.bounds, to: nil).contains(event.locationInWindow)
    }
}

struct GalleryTagManager: View {
    let model: GalleryModel
    @Environment(\.textSize) private var textSize

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Tags")
                .font(Theme.caption)
                .foregroundStyle(Theme.faded(0.7))
            if model.allTags.isEmpty {
                Text("No captures have a tag.")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.faded(0.7))
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(model.allTags, id: \.self) { tag in
                            GalleryTagManagerRow(model: model, tag: tag)
                        }
                    }
                    .padding(Theme.focusRingWidth)
                }
                .padding(-Theme.focusRingWidth)
                .frame(maxHeight: 260)
                Text("Tags are Finder tags, so a change here shows in Finder too.")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.faded(0.7))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(width: (260 * textSize.scale).rounded())
    }
}

private struct GalleryTagManagerRow: View {
    let model: GalleryModel
    let tag: String
    @State private var name: String
    @FocusState private var focused: Bool

    init(model: GalleryModel, tag: String) {
        self.model = model
        self.tag = tag
        _name = State(initialValue: tag)
    }

    var body: some View {
        HStack(spacing: 6) {
            TagDot(tag: tag)
            TextField("Tag name", text: $name)
                .font(Theme.body)
                .focused($focused)
                .themeField(focused: focused)
                .onSubmit { model.renameTag(tag, to: name) }
                .accessibilityLabel(Text("Tag name"))
            Button {
                model.deleteTag(tag)
            } label: {
                Image(systemName: "trash")
                    .font(.scaled(12, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.halo)
            .themeTip("Remove this tag from every capture")
            .accessibilityLabel(Text("Remove tag"))
        }
    }
}

struct TagDot: View {
    let tag: String
    var size: CGFloat = 9

    var body: some View {
        Circle()
            .fill(Self.color(of: tag).map { Color(nsColor: $0) } ?? Theme.tertiaryText)
            .frame(width: size, height: size)
    }

    static func color(of tag: String) -> NSColor? {
        let labels = NSWorkspace.shared.fileLabels, colors = NSWorkspace.shared.fileLabelColors
        guard let index = labels.firstIndex(where: { $0.caseInsensitiveCompare(tag) == .orderedSame }), index > 0, index < colors.count else {
            return nil
        }
        return colors[index]
    }
}

struct GalleryTagPopover: View {
    let model: GalleryModel
    let targets: [URL]
    @State private var name = ""
    @FocusState private var focused: Bool
    @Environment(\.textSize) private var textSize

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Add a tag", text: $name)
                .font(Theme.body)
                .focused($focused)
                .themeField(focused: focused)
                .onSubmit {
                    model.addTag(name, to: targets)
                    name = ""
                }
            if model.allTags.isEmpty {
                Text("Type a name and press Return. Tags show in Finder too.")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.faded(0.7))
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(model.allTags, id: \.self) { tag in
                            row(tag)
                        }
                    }
                    .padding(Theme.focusRingWidth)
                }
                .padding(-Theme.focusRingWidth)
                .frame(maxHeight: 220)
            }
        }
        .padding(12)
        .frame(width: (230 * textSize.scale).rounded())
        .defaultFocus($focused, true)
    }

    private func row(_ tag: String) -> some View {
        let coverage = GalleryTags.coverage(of: tag, on: targets, tagsOf: model.tags)
        return Button {
            model.toggleTag(tag, on: targets)
        } label: {
            HStack(spacing: 7) {
                Image(systemName: coverage == .all ? "checkmark.square.fill" : coverage == .some ? "minus.square" : "square")
                    .font(.scaled(12, weight: .bold))
                    .accessibilityHidden(true)
                TagDot(tag: tag)
                Text(verbatim: tag)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .font(.scaled(13, weight: .semibold))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.halo)
        .accessibilityAddTraits(coverage == .all ? .isSelected : [])
        .accessibilityValue(coverage == .some ? Text("On some") : Text(verbatim: ""))
    }
}
