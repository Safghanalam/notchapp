import AppKit
import Foundation
import Observation

@MainActor
@Observable
public final class FileShelfManager {
    public private(set) var items: [ShelfItem] = []
    public var selectedIDs: Set<UUID> = []
    public var hoveredItemID: UUID?
    public var thumbnails: [UUID: NSImage] = [:]

    private let storageURL: URL
    public let quickLook = QuickLookCoordinator()

    public init(storageURL: URL? = nil) {
        if let storageURL {
            self.storageURL = storageURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.storageURL = appSupport.appendingPathComponent("GlassNotch", isDirectory: true)
                .appendingPathComponent("shelf.json")
        }
        load()
    }

    public var itemCount: Int { items.count }

    public var hasSelection: Bool { !selectedIDs.isEmpty }

    public var targetURLsForAction: [URL] {
        let sourceItems: [ShelfItem]
        if selectedIDs.isEmpty {
            sourceItems = items
        } else {
            sourceItems = items.filter { selectedIDs.contains($0.id) }
        }
        return sourceItems.compactMap { $0.resolveURL() }
    }

    public func add(urls: [URL]) {
        var existingPaths = Set(items.compactMap { $0.resolveURL()?.path ?? $0.originalPath })
        var didChange = false

        for url in urls {
            let standardized = url.standardizedFileURL
            guard !existingPaths.contains(standardized.path) else { continue }
            guard let item = ShelfItem.make(from: standardized) else { continue }
            items.insert(item, at: 0)
            existingPaths.insert(standardized.path)
            didChange = true
        }

        if didChange {
            save()
        }
    }

    public func remove(id: UUID) {
        items.removeAll { $0.id == id }
        selectedIDs.remove(id)
        thumbnails.removeValue(forKey: id)
        if hoveredItemID == id { hoveredItemID = nil }
        save()
    }

    public func removeSelectedOrClear() {
        if selectedIDs.isEmpty {
            clearAll()
        } else {
            let removed = selectedIDs
            items.removeAll { removed.contains($0.id) }
            for id in removed { thumbnails.removeValue(forKey: id) }
            if let hovered = hoveredItemID, removed.contains(hovered) { hoveredItemID = nil }
            selectedIDs.removeAll()
            save()
        }
    }

    public func clearAll() {
        items.removeAll()
        selectedIDs.removeAll()
        thumbnails.removeAll()
        hoveredItemID = nil
        save()
    }

    @discardableResult
    public func pruneMissing() -> Int {
        let missingIDs = Set(items.filter { !$0.isAvailable }.map(\.id))
        guard !missingIDs.isEmpty else { return 0 }
        items.removeAll { missingIDs.contains($0.id) }
        selectedIDs.subtract(missingIDs)
        for id in missingIDs {
            thumbnails.removeValue(forKey: id)
        }
        if let hovered = hoveredItemID, missingIDs.contains(hovered) {
            hoveredItemID = nil
        }
        save()
        return missingIDs.count
    }

    public func loadThumbnailIfNeeded(for item: ShelfItem) async {
        guard thumbnails[item.id] == nil, let url = item.resolveURL() else { return }
        let image = await ShelfThumbnailLoader.shared.loadThumbnail(for: url)
        if items.contains(where: { $0.id == item.id }) {
            thumbnails[item.id] = image
        }
    }

    public func toggleSelection(id: UUID) {
        if selectedIDs.contains(id) {
            selectedIDs.remove(id)
        } else {
            selectedIDs.insert(id)
        }
    }

    public func copyToPasteboard() {
        let urls = targetURLsForAction
        guard !urls.isEmpty else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects(urls as [NSURL])
    }

    public func shareViaAirDrop() {
        let urls = targetURLsForAction
        guard !urls.isEmpty else { return }
        guard let service = NSSharingService(named: .sendViaAirDrop) else { return }
        if service.canPerform(withItems: urls) {
            service.perform(withItems: urls)
        }
    }

    public func revealInFinder(item: ShelfItem) {
        guard let url = item.resolveURL() else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    @discardableResult
    public func preview(item: ShelfItem) -> Bool {
        let available = items.compactMap { entry -> (UUID, URL)? in
            guard let url = entry.resolveURL() else { return nil }
            return (entry.id, url)
        }
        guard !available.isEmpty else { return false }
        let idx = available.firstIndex { $0.0 == item.id } ?? 0
        quickLook.preview(urls: available.map(\.1), startingAt: idx)
        return true
    }

    @discardableResult
    public func previewSelectedOrFirst() -> Bool {
        if let firstSelected = items.first(where: { selectedIDs.contains($0.id) && $0.isAvailable }) {
            return preview(item: firstSelected)
        }
        if let first = items.first(where: \.isAvailable) {
            return preview(item: first)
        }
        return false
    }

    public func urlsForDragging(startingWith item: ShelfItem) -> [URL] {
        if selectedIDs.contains(item.id) {
            return targetURLsForAction
        }
        return item.resolveURL().map { [$0] } ?? []
    }

    public func save() {
        do {
            let dir = storageURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(items)
            try data.write(to: storageURL, options: [.atomic])
        } catch {
            // Keep running cleanly if persistence fails.
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: storageURL),
              let decoded = try? JSONDecoder().decode([ShelfItem].self, from: data) else {
            return
        }
        items = decoded
    }
}
