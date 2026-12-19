import AppKit
import Foundation
import QuickLookThumbnailing

public struct ShelfItem: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let bookmarkData: Data
    public let displayName: String
    public let originalPath: String
    public let fileSize: Int64
    public let addedAt: Date

    public init(
        id: UUID = UUID(),
        bookmarkData: Data,
        displayName: String,
        originalPath: String,
        fileSize: Int64,
        addedAt: Date = Date()
    ) {
        self.id = id
        self.bookmarkData = bookmarkData
        self.displayName = displayName
        self.originalPath = originalPath
        self.fileSize = fileSize
        self.addedAt = addedAt
    }

    public static func make(from url: URL) -> ShelfItem? {
        let standardized = url.standardizedFileURL
        guard FileManager.default.fileExists(atPath: standardized.path) else { return nil }
        guard let bookmark = try? standardized.bookmarkData(
            options: [.minimalBookmark],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        ) else {
            return nil
        }

        let values = try? standardized.resourceValues(forKeys: [.fileSizeKey, .totalFileSizeKey, .localizedNameKey])
        let size = Int64(values?.fileSize ?? values?.totalFileSize ?? 0)
        let name = values?.localizedName ?? standardized.lastPathComponent

        return ShelfItem(
            bookmarkData: bookmark,
            displayName: name,
            originalPath: standardized.path,
            fileSize: size
        )
    }

    public func resolveURL() -> URL? {
        var isStale = false
        if let resolved = try? URL(
            resolvingBookmarkData: bookmarkData,
            options: [.withoutUI],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        ), FileManager.default.fileExists(atPath: resolved.path) {
            return resolved.standardizedFileURL
        }

        let fallback = URL(fileURLWithPath: originalPath).standardizedFileURL
        return FileManager.default.fileExists(atPath: fallback.path) ? fallback : nil
    }

    public var isAvailable: Bool {
        resolveURL() != nil
    }

    public var formattedSize: String {
        guard fileSize > 0 else {
            if let url = resolveURL() {
                var isDir: ObjCBool = false
                if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
                    return "Folder"
                }
            }
            return "—"
        }
        return ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }
}

@MainActor
public final class ShelfThumbnailLoader {
    public static let shared = ShelfThumbnailLoader()
    private let cache = NSCache<NSString, NSImage>()

    private init() {
        cache.countLimit = 100
    }

    public func loadThumbnail(for url: URL, size: CGSize = CGSize(width: 96, height: 96)) async -> NSImage {
        let key = url.path as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }

        let scale = NSScreen.main?.backingScaleFactor ?? 2.0
        let request = QLThumbnailGenerator.Request(
            fileAt: url,
            size: size,
            scale: scale,
            representationTypes: .thumbnail
        )

        let image: NSImage? = await withCheckedContinuation { continuation in
            QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { rep, _ in
                continuation.resume(returning: rep?.nsImage)
            }
        }

        let finalImage = image ?? NSWorkspace.shared.icon(forFile: url.path)
        cache.setObject(finalImage, forKey: key)
        return finalImage
    }
}
