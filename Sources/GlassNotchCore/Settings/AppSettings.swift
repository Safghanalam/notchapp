import Foundation
import Observation

public enum NotchTab: String, CaseIterable, Codable, Identifiable, Sendable {
    case media
    case calendar
    case files

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .media: return "Media"
        case .calendar: return "Calendar"
        case .files: return "File Box"
        }
    }

    public var symbolName: String {
        switch self {
        case .media: return "music.note"
        case .calendar: return "calendar"
        case .files: return "tray.and.arrow.down.fill"
        }
    }
}

public enum MediaSource: String, CaseIterable, Codable, Identifiable, Sendable {
    case appleMusic
    case spotify
    case appleTV
    case safari
    case brave
    case chrome

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .appleMusic: return "Music"
        case .spotify: return "Spotify"
        case .appleTV: return "Apple TV"
        case .safari: return "Safari (YouTube)"
        case .brave: return "Brave (YouTube)"
        case .chrome: return "Chrome (YouTube)"
        }
    }

    public var shortName: String {
        switch self {
        case .appleMusic: return "Music"
        case .spotify: return "Spotify"
        case .appleTV: return "TV"
        case .safari: return "Safari"
        case .brave: return "Brave"
        case .chrome: return "Chrome"
        }
    }

    public var bundleIdentifier: String {
        switch self {
        case .appleMusic: return "com.apple.Music"
        case .spotify: return "com.spotify.client"
        case .appleTV: return "com.apple.TV"
        case .safari: return "com.apple.Safari"
        case .brave: return "com.brave.Browser"
        case .chrome: return "com.google.Chrome"
        }
    }

    public var symbolName: String {
        switch self {
        case .appleMusic: return "music.note"
        case .spotify: return "waveform"
        case .appleTV: return "tv"
        case .safari, .brave, .chrome: return "play.rectangle.fill"
        }
    }

    public var isBrowser: Bool {
        switch self {
        case .safari, .brave, .chrome: return true
        default: return false
        }
    }
}

@MainActor
@Observable
public final class AppSettings {
    private enum Keys {
        static let hoverOpenDelay = "hoverOpenDelay"
        static let hoverCloseDelay = "hoverCloseDelay"
        static let enabledMediaSources = "enabledMediaSources"
        static let selectedCalendarIDs = "selectedCalendarIDs"
        static let showOnExternalDisplays = "showOnExternalDisplays"
        static let hideInFullscreen = "hideInFullscreen"
        static let lastSelectedTab = "lastSelectedTab"
        static let expandOnHover = "expandOnHover"
    }

    private let defaults: UserDefaults

    public var hoverOpenDelay: Double {
        didSet { defaults.set(hoverOpenDelay, forKey: Keys.hoverOpenDelay) }
    }

    public var hoverCloseDelay: Double {
        didSet { defaults.set(hoverCloseDelay, forKey: Keys.hoverCloseDelay) }
    }

    public var expandOnHover: Bool {
        didSet { defaults.set(expandOnHover, forKey: Keys.expandOnHover) }
    }

    public var enabledMediaSources: Set<MediaSource> {
        didSet {
            let raw = enabledMediaSources.map(\.rawValue)
            defaults.set(raw, forKey: Keys.enabledMediaSources)
        }
    }

    public var selectedCalendarIDs: Set<String> {
        didSet { defaults.set(Array(selectedCalendarIDs), forKey: Keys.selectedCalendarIDs) }
    }

    public var showOnExternalDisplays: Bool {
        didSet { defaults.set(showOnExternalDisplays, forKey: Keys.showOnExternalDisplays) }
    }

    public var hideInFullscreen: Bool {
        didSet { defaults.set(hideInFullscreen, forKey: Keys.hideInFullscreen) }
    }

    public var lastSelectedTab: NotchTab {
        didSet { defaults.set(lastSelectedTab.rawValue, forKey: Keys.lastSelectedTab) }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let openDelay = defaults.object(forKey: Keys.hoverOpenDelay) as? Double ?? 0.16
        self.hoverOpenDelay = min(max(openDelay, 0.05), 0.6)

        let closeDelay = defaults.object(forKey: Keys.hoverCloseDelay) as? Double ?? 0.30
        self.hoverCloseDelay = min(max(closeDelay, 0.10), 0.8)

        self.expandOnHover = defaults.object(forKey: Keys.expandOnHover) as? Bool ?? true

        if let rawSources = defaults.stringArray(forKey: Keys.enabledMediaSources) {
            self.enabledMediaSources = Set(rawSources.compactMap(MediaSource.init(rawValue:)))
        } else {
            self.enabledMediaSources = Set(MediaSource.allCases)
        }

        if let rawCalendars = defaults.stringArray(forKey: Keys.selectedCalendarIDs) {
            self.selectedCalendarIDs = Set(rawCalendars)
        } else {
            self.selectedCalendarIDs = []
        }

        self.showOnExternalDisplays = defaults.object(forKey: Keys.showOnExternalDisplays) as? Bool ?? true
        self.hideInFullscreen = defaults.object(forKey: Keys.hideInFullscreen) as? Bool ?? false

        if let rawTab = defaults.string(forKey: Keys.lastSelectedTab), let tab = NotchTab(rawValue: rawTab) {
            self.lastSelectedTab = tab
        } else {
            self.lastSelectedTab = .media
        }
    }

    public func isMediaSourceEnabled(_ source: MediaSource) -> Bool {
        enabledMediaSources.contains(source)
    }

    public func setMediaSource(_ source: MediaSource, enabled: Bool) {
        if enabled {
            enabledMediaSources.insert(source)
        } else {
            enabledMediaSources.remove(source)
        }
    }
}
