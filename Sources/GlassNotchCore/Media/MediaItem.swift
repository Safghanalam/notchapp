import AppKit
import Foundation

public struct MediaItem: Equatable, Sendable {
    public let title: String
    public let subtitle: String
    public let source: MediaSource
    public let isPlaying: Bool
    public let duration: TimeInterval
    public let elapsed: TimeInterval
    public let artworkURL: URL?
    public let sourceURL: URL?
    public let canSeek: Bool
    public let tabWindowIndex: Int?
    public let tabIndex: Int?

    public init(
        title: String,
        subtitle: String,
        source: MediaSource,
        isPlaying: Bool,
        duration: TimeInterval = 0,
        elapsed: TimeInterval = 0,
        artworkURL: URL? = nil,
        sourceURL: URL? = nil,
        canSeek: Bool = false,
        tabWindowIndex: Int? = nil,
        tabIndex: Int? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.source = source
        self.isPlaying = isPlaying
        self.duration = duration
        self.elapsed = elapsed
        self.artworkURL = artworkURL
        self.sourceURL = sourceURL
        self.canSeek = canSeek
        self.tabWindowIndex = tabWindowIndex
        self.tabIndex = tabIndex
    }

    public var isYouTube: Bool {
        guard let host = sourceURL?.host?.lowercased() else { return false }
        return host.contains("youtube.com") || host.contains("youtu.be")
    }

    public var sourceBadgeTitle: String {
        if isYouTube {
            return "YouTube · \(source.shortName)"
        }
        return source.shortName
    }
}

public enum YouTubeParser {
    /// Extracts the 11-character YouTube video ID from standard watch, youtu.be, shorts, embed, and music URLs.
    public static func extractVideoID(from urlString: String) -> String? {
        guard let url = URL(string: urlString),
              let host = url.host?.lowercased() else {
            return nil
        }

        if host == "youtu.be" || host.hasSuffix(".youtu.be") {
            let candidate = url.pathComponents.dropFirst().first
            return validateID(candidate)
        }

        guard host.contains("youtube.com") || host.contains("youtube-nocookie.com") else {
            return nil
        }

        if let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let v = components.queryItems?.first(where: { $0.name == "v" })?.value {
            return validateID(v)
        }

        let parts = url.pathComponents.filter { $0 != "/" }
        if parts.count >= 2, ["shorts", "embed", "live", "v"].contains(parts[0].lowercased()) {
            return validateID(parts[1])
        }

        return nil
    }

    public static func thumbnailURL(forVideoID videoID: String) -> URL? {
        // mqdefault is pure 16:9 (320x180) with zero black letterbox bars.
        URL(string: "https://img.youtube.com/vi/\(videoID)/mqdefault.jpg")
    }

    public static func isYouTubeURL(_ urlString: String) -> Bool {
        guard let url = URL(string: urlString),
              let host = url.host?.lowercased() else {
            return false
        }
        return host.contains("youtube.com") || host == "youtu.be" || host.hasSuffix(".youtu.be")
    }

    public static func cleanTabTitle(_ rawTitle: String) -> String {
        var title = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)

        // Remove leading notification counts like "(3) " or "(12) ".
        if let range = title.range(of: #"^\(\d+\)\s*"#, options: .regularExpression) {
            title.removeSubrange(range)
        }

        for suffix in [" - YouTube Music", " - YouTube", " — YouTube"] {
            if title.hasSuffix(suffix) {
                title = String(title.dropLast(suffix.count))
                break
            }
        }

        return title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func validateID(_ candidate: String?) -> String? {
        guard let candidate, candidate.count >= 6 else { return nil }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        guard candidate.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
            return nil
        }
        return candidate
    }
}
