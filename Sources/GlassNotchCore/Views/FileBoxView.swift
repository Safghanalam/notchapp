import AppKit
import SwiftUI

public struct FileBoxView: View {
    let fileShelf: FileShelfManager
    let isDragTargeted: Bool

    public init(fileShelf: FileShelfManager, isDragTargeted: Bool) {
        self.fileShelf = fileShelf
        self.isDragTargeted = isDragTargeted
    }

    public var body: some View {
        VStack(spacing: 8) {
            if fileShelf.items.isEmpty {
                emptyDropZone
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(fileShelf.items) { item in
                            ShelfTileView(item: item, fileShelf: fileShelf)
                        }
                    }
                    .padding(.horizontal, 4)
                    .padding(.vertical, 4)
                }
                .frame(maxHeight: .infinity)

                actionBar
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay {
            if isDragTargeted {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.cyan.opacity(0.75), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                    .padding(6)
            }
        }
    }

    private var emptyDropZone: some View {
        VStack(spacing: 8) {
            Image(systemName: isDragTargeted ? "tray.and.arrow.down.fill" : "square.and.arrow.down.on.square")
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(isDragTargeted ? Color.cyan : .white.opacity(0.65))
                .symbolEffect(.bounce, value: isDragTargeted)

            Text(isDragTargeted ? "Release to add to File Box" : "Drop files onto the notch")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.9))

            Text("Collect files here to AirDrop, Quick Look, or drag out anywhere.")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(
                    isDragTargeted ? Color.cyan.opacity(0.65) : .white.opacity(0.18),
                    style: StrokeStyle(lineWidth: 1.2, dash: [6, 5])
                )
        }
    }

    private var actionBar: some View {
        HStack(spacing: 8) {
            Text(
                fileShelf.hasSelection
                ? "\(fileShelf.selectedIDs.count) selected"
                : "\(fileShelf.itemCount) \(fileShelf.itemCount == 1 ? "item" : "items")"
            )
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(.white.opacity(0.6))

            if fileShelf.items.contains(where: { !$0.isAvailable }) {
                actionPill(title: "Prune", symbol: "sparkles", tint: .orange.opacity(0.32)) {
                    fileShelf.pruneMissing()
                }
            }

            Spacer()

            actionPill(title: "AirDrop", symbol: "paperplane.fill", tint: .blue.opacity(0.45)) {
                fileShelf.shareViaAirDrop()
            }

            actionPill(title: "Copy", symbol: "doc.on.doc", tint: nil) {
                fileShelf.copyToPasteboard()
            }

            actionPill(title: fileShelf.hasSelection ? "Remove" : "Clear", symbol: "trash", tint: .red.opacity(0.32)) {
                fileShelf.removeSelectedOrClear()
            }
        }
    }

    private func actionPill(title: String, symbol: String, tint: Color?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 9.5, weight: .semibold))
                Text(title)
                    .font(.system(size: 10.5, weight: .semibold))
            }
            .foregroundStyle(.white.opacity(0.92))
            .padding(.horizontal, 10)
            .padding(.vertical, 4.5)
            .glassEffect(
                tint.map { .regular.tint($0).interactive() } ?? .regular.interactive(),
                in: Capsule()
            )
        }
        .buttonStyle(GlassSpringButtonStyle(pressedScale: 0.90))
    }
}

private struct ShelfTileView: View {
    let item: ShelfItem
    let fileShelf: FileShelfManager

    private var thumbnail: NSImage? { fileShelf.thumbnails[item.id] }
    private var isHovering: Bool { fileShelf.hoveredItemID == item.id }
    private var isSelected: Bool { fileShelf.selectedIDs.contains(item.id) }
    private var isAvailable: Bool { item.isAvailable }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 5) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(.white.opacity(0.08))

                    if let thumbnail {
                        Image(nsImage: thumbnail)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 54, height: 54)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    } else {
                        Image(systemName: "doc")
                            .font(.system(size: 22, weight: .light))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                }
                .frame(width: 74, height: 66)
                .opacity(isAvailable ? 1.0 : 0.4)

                VStack(spacing: 1) {
                    Text(item.displayName)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(isAvailable ? 0.9 : 0.45))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(width: 78)

                    Text(isAvailable ? item.formattedSize : "Missing")
                        .font(.system(size: 8.5))
                        .foregroundStyle(isAvailable ? .white.opacity(0.48) : .orange.opacity(0.8))
                }
            }
            .padding(6)
            .overlay {
                MultiFileDragSource(
                    dragItemsProvider: {
                        let urls = fileShelf.urlsForDragging(startingWith: item)
                        let draggedURL = item.resolveURL()
                        return urls.map { url in
                            let image: NSImage
                            if url == draggedURL, let thumbnail {
                                image = thumbnail
                            } else {
                                image = NSWorkspace.shared.icon(forFile: url.path)
                            }
                            return (url: url, image: image)
                        }
                    },
                    onClick: {
                        fileShelf.toggleSelection(id: item.id)
                    },
                    onDoubleClick: {
                        fileShelf.preview(item: item)
                    }
                )
            }

            if isHovering {
                HStack(spacing: 3) {
                    if isAvailable {
                        Button {
                            fileShelf.preview(item: item)
                        } label: {
                            Image(systemName: "eye.fill")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 18, height: 18)
                                .background(Circle().fill(.black.opacity(0.7)))
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        fileShelf.remove(id: item.id)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 18, height: 18)
                            .background(Circle().fill(.black.opacity(0.7)))
                    }
                    .buttonStyle(.plain)
                }
                .padding(10)
            } else if isSelected {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(.cyan)
                    .padding(10)
                    .allowsHitTesting(false)
            }
        }
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isSelected ? .white.opacity(0.14) : .white.opacity(0.05))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(isSelected ? Color.cyan.opacity(0.7) : .white.opacity(0.12), lineWidth: isSelected ? 1.2 : 0.6)
                }
        }
        .onHover { hovering in
            if hovering {
                fileShelf.hoveredItemID = item.id
            } else if fileShelf.hoveredItemID == item.id {
                fileShelf.hoveredItemID = nil
            }
        }
        .contextMenu {
            if isAvailable {
                Button("Quick Look") { fileShelf.preview(item: item) }
                Button("Reveal in Finder") { fileShelf.revealInFinder(item: item) }
                Divider()
                Button("AirDrop") {
                    if let url = item.resolveURL() {
                        NSSharingService(named: .sendViaAirDrop)?.perform(withItems: [url])
                    }
                }
                Button("Copy") {
                    if let url = item.resolveURL() {
                        let pb = NSPasteboard.general
                        pb.clearContents()
                        pb.writeObjects([url as NSURL])
                    }
                }
                Divider()
            }
            Button("Remove", role: .destructive) { fileShelf.remove(id: item.id) }
        }
        .task(id: item.id) {
            await fileShelf.loadThumbnailIfNeeded(for: item)
        }
    }
}

private struct MultiFileDragSource: NSViewRepresentable {
    let dragItemsProvider: () -> [(url: URL, image: NSImage)]
    let onClick: () -> Void
    let onDoubleClick: () -> Void

    func makeNSView(context: Context) -> ShelfDragSourceView {
        let view = ShelfDragSourceView()
        view.dragItemsProvider = dragItemsProvider
        view.onClick = onClick
        view.onDoubleClick = onDoubleClick
        return view
    }

    func updateNSView(_ nsView: ShelfDragSourceView, context: Context) {
        nsView.dragItemsProvider = dragItemsProvider
        nsView.onClick = onClick
        nsView.onDoubleClick = onDoubleClick
    }
}

@MainActor
final class ShelfDragSourceView: NSView, NSDraggingSource {
    var dragItemsProvider: () -> [(url: URL, image: NSImage)] = { [] }
    var onClick: () -> Void = {}
    var onDoubleClick: () -> Void = {}

    private var mouseDownEvent: NSEvent?
    private var dragOrigin: NSPoint?
    private var didStartDrag = false

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        if let event = NSApp.currentEvent {
            if event.type == .rightMouseDown || (event.type == .leftMouseDown && event.modifierFlags.contains(.control)) {
                return nil
            }
        }
        return super.hitTest(point)
    }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            mouseDownEvent = nil
            dragOrigin = nil
            didStartDrag = false
            onDoubleClick()
            return
        }
        mouseDownEvent = event
        dragOrigin = convert(event.locationInWindow, from: nil)
        didStartDrag = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let mouseDownEvent, let dragOrigin, !didStartDrag else { return }
        let current = convert(event.locationInWindow, from: nil)
        guard hypot(current.x - dragOrigin.x, current.y - dragOrigin.y) >= 4.0 else { return }

        let entries = dragItemsProvider()
        guard !entries.isEmpty else { return }
        didStartDrag = true

        let iconSize: CGFloat = 52
        let baseOrigin = NSPoint(
            x: max(0, (bounds.width - iconSize) / 2),
            y: max(0, (bounds.height - iconSize) / 2)
        )

        let draggingItems: [NSDraggingItem] = entries.enumerated().map { index, entry in
            let draggingItem = NSDraggingItem(pasteboardWriter: entry.url as NSURL)
            let offset = CGFloat(min(index, 4)) * 5.0
            let frame = NSRect(
                x: baseOrigin.x + offset,
                y: baseOrigin.y - offset,
                width: iconSize,
                height: iconSize
            )
            draggingItem.setDraggingFrame(frame, contents: entry.image)
            return draggingItem
        }

        let session = beginDraggingSession(with: draggingItems, event: mouseDownEvent, source: self)
        session.draggingFormation = .pile
        session.animatesToStartingPositionsOnCancelOrFail = true
    }

    override func mouseUp(with event: NSEvent) {
        let shouldClick = !didStartDrag && mouseDownEvent?.clickCount == 1
        mouseDownEvent = nil
        dragOrigin = nil
        didStartDrag = false
        if shouldClick {
            onClick()
        }
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .outsideApplication ? [.copy, .link] : []
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        mouseDownEvent = nil
        dragOrigin = nil
        didStartDrag = false
    }
}
