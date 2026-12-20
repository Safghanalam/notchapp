import AppKit
import Foundation
import Observation

@MainActor
@Observable
public final class MediaController {
    public private(set) var currentItem: MediaItem?
    public private(set) var artworkImage: NSImage?
    public private(set) var permissionWarnings: [MediaSource: String] = [:]
    public private(set) var jsDisabledSources: Set<MediaSource> = []
    public var isNotchExpanded: Bool = false
    public var isScrubbing: Bool = false
    public var scrubValue: Double = 0

    private struct CachedBrowserTab: Sendable {
        let windowIndex: Int
        let tabIndex: Int
    }

    private let settings: AppSettings
    private let scriptRunner = AppleScriptRunner()
    private let artworkCache = NSCache<NSString, NSImage>()
    private var lastArtworkKey: String?
    private var lastBrowserTabCache: [MediaSource: CachedBrowserTab] = [:]
    private var pollTimer: Timer?
    private var currentPollInterval: TimeInterval = 3.0
    private var elapsedTickTimer: Timer?
    private var notificationObservers: [NSObjectProtocol] = []
    private var workspaceObservers: [NSObjectProtocol] = []
    private var isScreenAsleep = false
    private var isRefreshing = false

    private static let fieldSeparator = "|||GLASSNOTCH|||"

    public init(settings: AppSettings) {
        self.settings = settings
        artworkCache.countLimit = 40
    }

    public func start() {
        guard notificationObservers.isEmpty && workspaceObservers.isEmpty else { return }

        let dnc = DistributedNotificationCenter.default()
        let names: [Notification.Name] = [
            Notification.Name("com.apple.Music.playerInfo"),
            Notification.Name("com.spotify.client.PlaybackStateChanged"),
            Notification.Name("com.apple.TV.playerInfo")
        ]
        for name in names {
            let observer = dnc.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    await self?.refresh()
                }
            }
            notificationObservers.append(observer)
        }

        let wnc = NSWorkspace.shared.notificationCenter
        let sleepObserver = wnc.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                self?.handleScreensDidSleep()
            }
        }
        let wakeObserver = wnc.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                self?.handleScreensDidWake()
            }
        }
        workspaceObservers.append(contentsOf: [sleepObserver, wakeObserver])

        isScreenAsleep = false
        startTimers()

        Task { @MainActor in
            await refresh()
        }
    }

    public func stop() {
        let dnc = DistributedNotificationCenter.default()
        for observer in notificationObservers {
            dnc.removeObserver(observer)
        }
        notificationObservers.removeAll()

        let wnc = NSWorkspace.shared.notificationCenter
        for observer in workspaceObservers {
            wnc.removeObserver(observer)
        }
        workspaceObservers.removeAll()

        pollTimer?.invalidate()
        pollTimer = nil
        elapsedTickTimer?.invalidate()
        elapsedTickTimer = nil
        isScreenAsleep = false
    }

    private func handleScreensDidSleep() {
        isScreenAsleep = true
        pollTimer?.invalidate()
        pollTimer = nil
        elapsedTickTimer?.invalidate()
        elapsedTickTimer = nil
    }

    private func handleScreensDidWake() {
        isScreenAsleep = false
        startTimers()
        Task { @MainActor in
            await refresh()
        }
    }

    private func startTimers() {
        guard !isScreenAsleep, !notificationObservers.isEmpty else { return }
        schedulePollTimer(interval: desiredPollInterval())

        if elapsedTickTimer == nil {
            // Smooth local progress advancement between polls while playing.
            elapsedTickTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    self?.advanceElapsedLocally()
                }
            }
        }
    }

    private func desiredPollInterval() -> TimeInterval {
        if currentItem?.isPlaying == true {
            return 2.0
        }
        return 3.0
    }

    private func schedulePollTimer(interval: TimeInterval) {
        guard !isScreenAsleep, !notificationObservers.isEmpty else { return }
        if pollTimer != nil && currentPollInterval == interval { return }
        pollTimer?.invalidate()
        currentPollInterval = interval
        pollTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.refresh()
            }
        }
    }

    public func refresh() async {
        guard !isRefreshing, !isScreenAsleep else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        let runningBundles = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        var candidates: [MediaItem] = []

        if settings.isMediaSourceEnabled(.appleMusic), runningBundles.contains(MediaSource.appleMusic.bundleIdentifier) {
            if let item = await queryAppleMediaApp(appName: "Music", source: .appleMusic, supportsAlbum: true) {
                candidates.append(item)
            }
        }

        if settings.isMediaSourceEnabled(.spotify), runningBundles.contains(MediaSource.spotify.bundleIdentifier) {
            if let item = await querySpotify() {
                candidates.append(item)
            }
        }

        if settings.isMediaSourceEnabled(.appleTV), runningBundles.contains(MediaSource.appleTV.bundleIdentifier) {
            if let item = await queryAppleMediaApp(appName: "TV", source: .appleTV, supportsAlbum: false) {
                candidates.append(item)
            }
        }

        for browser in [MediaSource.brave, .chrome, .safari] {
            if settings.isMediaSourceEnabled(browser), runningBundles.contains(browser.bundleIdentifier) {
                if let item = await queryBrowserYouTube(source: browser) {
                    candidates.append(item)
                }
            }
        }

        // Prefer actively playing sources; preserve the current source if multiple are paused.
        let chosen: MediaItem?
        if let playing = candidates.first(where: \.isPlaying) {
            chosen = playing
        } else if let current = currentItem,
                  let stillPresent = candidates.first(where: { $0.source == current.source }) {
            chosen = stillPresent
        } else {
            chosen = candidates.first
        }

        if isScrubbing {
            await updateArtwork(for: currentItem)
        } else {
            currentItem = chosen
            await updateArtwork(for: chosen)
        }

        schedulePollTimer(interval: desiredPollInterval())
    }

    public func togglePlayPause() {
        guard let item = currentItem else {
            MediaKeySender.send(.playPause)
            return
        }

        Task {
            switch item.source {
            case .appleMusic:
                _ = await scriptRunner.run(#"tell application "Music" to playpause"#)
            case .spotify:
                _ = await scriptRunner.run(#"tell application "Spotify" to playpause"#)
            case .appleTV:
                _ = await scriptRunner.run(#"tell application "TV" to playpause"#)
            case .safari, .brave, .chrome:
                let handled = await executeBrowserVideoAction(source: item.source, action: .togglePlay, item: item)
                if !handled {
                    MediaKeySender.send(.playPause)
                }
            }
            try? await Task.sleep(for: .milliseconds(250))
            await refresh()
        }
    }

    public func nextTrack() {
        guard let item = currentItem else {
            MediaKeySender.send(.next)
            return
        }

        Task {
            switch item.source {
            case .appleMusic:
                _ = await scriptRunner.run(#"tell application "Music" to next track"#)
            case .spotify:
                _ = await scriptRunner.run(#"tell application "Spotify" to next track"#)
            case .appleTV:
                _ = await scriptRunner.run(#"tell application "TV" to next track"#)
            case .safari, .brave, .chrome:
                let handled = await executeBrowserVideoAction(source: item.source, action: .next, item: item)
                if !handled {
                    MediaKeySender.send(.next)
                }
            }
            try? await Task.sleep(for: .milliseconds(300))
            await refresh()
        }
    }

    public func previousTrack() {
        guard let item = currentItem else {
            MediaKeySender.send(.previous)
            return
        }

        Task {
            switch item.source {
            case .appleMusic:
                _ = await scriptRunner.run(#"tell application "Music" to previous track"#)
            case .spotify:
                _ = await scriptRunner.run(#"tell application "Spotify" to previous track"#)
            case .appleTV:
                _ = await scriptRunner.run(#"tell application "TV" to previous track"#)
            case .safari, .brave, .chrome:
                let handled = await executeBrowserVideoAction(source: item.source, action: .previous, item: item)
                if !handled {
                    MediaKeySender.send(.previous)
                }
            }
            try? await Task.sleep(for: .milliseconds(300))
            await refresh()
        }
    }

    public func seek(to seconds: TimeInterval) {
        guard let item = currentItem, item.canSeek else { return }
        let clamped = max(0, min(seconds, item.duration > 0 ? item.duration : seconds))

        // Optimistically update the displayed timestamp immediately so scrubbing feels instant.
        currentItem = MediaItem(
            title: item.title,
            subtitle: item.subtitle,
            source: item.source,
            isPlaying: item.isPlaying,
            duration: item.duration,
            elapsed: clamped,
            artworkURL: item.artworkURL,
            sourceURL: item.sourceURL,
            canSeek: item.canSeek,
            tabWindowIndex: item.tabWindowIndex,
            tabIndex: item.tabIndex
        )

        Task {
            switch item.source {
            case .appleMusic:
                _ = await scriptRunner.run(#"tell application "Music" to set player position to \#(clamped)"#)
            case .spotify:
                _ = await scriptRunner.run(#"tell application "Spotify" to set player position to \#(clamped)"#)
            case .appleTV:
                _ = await scriptRunner.run(#"tell application "TV" to set player position to \#(clamped)"#)
            case .safari, .brave, .chrome:
                if let wIdx = item.tabWindowIndex, let tIdx = item.tabIndex {
                    let js = "(function(){const v=document.querySelector('video'); if(v && isFinite(\(clamped))){v.currentTime=\(clamped); return 'ok';} return 'none';})()"
                    _ = await runJavaScript(js, in: item.source, windowIndex: wIdx, tabIndex: tIdx)
                }
            }
            try? await Task.sleep(for: .milliseconds(200))
            await refresh()
        }
    }

    public func openSourceApp() {
        guard let item = currentItem else { return }
        if item.source.isBrowser, let wIdx = item.tabWindowIndex, let tIdx = item.tabIndex {
            Task {
                await focusBrowserTab(source: item.source, windowIndex: wIdx, tabIndex: tIdx)
            }
            return
        }
        if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: item.source.bundleIdentifier) {
            NSWorkspace.shared.openApplication(at: appURL, configuration: NSWorkspace.OpenConfiguration())
        }
    }

    private func advanceElapsedLocally() {
        guard !isScrubbing, let item = currentItem, item.isPlaying, item.duration > 0 else { return }
        let nextElapsed = min(item.duration, item.elapsed + 1)
        currentItem = MediaItem(
            title: item.title,
            subtitle: item.subtitle,
            source: item.source,
            isPlaying: item.isPlaying,
            duration: item.duration,
            elapsed: nextElapsed,
            artworkURL: item.artworkURL,
            sourceURL: item.sourceURL,
            canSeek: item.canSeek,
            tabWindowIndex: item.tabWindowIndex,
            tabIndex: item.tabIndex
        )
    }

    private func queryAppleMediaApp(appName: String, source: MediaSource, supportsAlbum: Bool) async -> MediaItem? {
        let sep = Self.fieldSeparator
        let artistExpr = supportsAlbum ? "artist of current track" : "show of current track"
        let script = """
        tell application "\(appName)"
            if player state is stopped then return ""
            set pState to (player state as string)
            set tName to ""
            set tSub to ""
            set tDur to 0
            set tPos to 0
            try
                set tName to name of current track
            end try
            try
                set tSub to \(artistExpr)
            end try
            try
                set tDur to duration of current track
            end try
            try
                set tPos to player position
            end try
            return pState & "\(sep)" & tName & "\(sep)" & tSub & "\(sep)" & (tDur as string) & "\(sep)" & (tPos as string)
        end tell
        """

        let result = await scriptRunner.run(script)
        recordPermissionState(result, for: source)
        guard let raw = result.stringValue, !raw.isEmpty else { return nil }

        let parts = raw.components(separatedBy: sep)
        guard parts.count >= 5 else { return nil }

        let state = parts[0].lowercased()
        let title = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return nil }

        let subtitle = parts[2].trimmingCharacters(in: .whitespacesAndNewlines)
        let duration = Double(parts[3].replacingOccurrences(of: ",", with: ".")) ?? 0
        let elapsed = Double(parts[4].replacingOccurrences(of: ",", with: ".")) ?? 0

        return MediaItem(
            title: title,
            subtitle: subtitle.isEmpty ? source.shortName : subtitle,
            source: source,
            isPlaying: state == "playing",
            duration: duration,
            elapsed: elapsed,
            artworkURL: nil,
            sourceURL: nil,
            canSeek: duration > 0
        )
    }

    private func querySpotify() async -> MediaItem? {
        let sep = Self.fieldSeparator
        let script = """
        tell application "Spotify"
            if player state is stopped then return ""
            set pState to (player state as string)
            set tName to name of current track
            set tArtist to artist of current track
            set tDur to (duration of current track) / 1000.0
            set tPos to player position
            set tArt to ""
            try
                set tArt to artwork url of current track
            end try
            return pState & "\(sep)" & tName & "\(sep)" & tArtist & "\(sep)" & (tDur as string) & "\(sep)" & (tPos as string) & "\(sep)" & tArt
        end tell
        """

        let result = await scriptRunner.run(script)
        recordPermissionState(result, for: .spotify)
        guard let raw = result.stringValue, !raw.isEmpty else { return nil }

        let parts = raw.components(separatedBy: sep)
        guard parts.count >= 6 else { return nil }

        let title = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return nil }

        let artURL = URL(string: parts[5].trimmingCharacters(in: .whitespacesAndNewlines))
        let duration = Double(parts[3].replacingOccurrences(of: ",", with: ".")) ?? 0
        let elapsed = Double(parts[4].replacingOccurrences(of: ",", with: ".")) ?? 0

        return MediaItem(
            title: title,
            subtitle: parts[2].trimmingCharacters(in: .whitespacesAndNewlines),
            source: .spotify,
            isPlaying: parts[0].lowercased() == "playing",
            duration: duration,
            elapsed: elapsed,
            artworkURL: artURL,
            sourceURL: nil,
            canSeek: duration > 0
        )
    }

    private func queryBrowserYouTube(source: MediaSource) async -> MediaItem? {
        let appName: String
        switch source {
        case .brave: appName = "Brave Browser"
        case .chrome: appName = "Google Chrome"
        case .safari: appName = "Safari"
        default: return nil
        }

        let sep = Self.fieldSeparator
        var cachedProbeItem: MediaItem?
        var cachedProbePlayback: (windowIndex: Int, tabIndex: Int, info: BrowserPlaybackInfo)?

        // Fast path: probe the last active YouTube tab directly before scanning all windows/tabs.
        if let cached = lastBrowserTabCache[source] {
            let titleProp = source == .safari ? "name" : "title"
            let activeTabExpr = source == .safari ? "index of current tab of w" : "active tab index of w"
            let probeScript = """
            tell application "\(appName)"
                if (count of windows) < \(cached.windowIndex) then return ""
                try
                    set w to window \(cached.windowIndex)
                    if (count of tabs of w) < \(cached.tabIndex) then return ""
                    set t to tab \(cached.tabIndex) of w
                    set u to URL of t
                    if u contains "youtube.com/watch" or u contains "youtube.com/shorts" or u contains "music.youtube.com" or u contains "youtu.be/" then
                        set ttl to ""
                        try
                            set ttl to \(titleProp) of t
                        end try
                        set isCur to "0"
                        if \(cached.tabIndex) is (\(activeTabExpr)) and \(cached.windowIndex) is 1 then set isCur to "1"
                        return u & "\(sep)" & ttl & "\(sep)" & "\(cached.windowIndex)" & "\(sep)" & "\(cached.tabIndex)" & "\(sep)" & isCur
                    end if
                end try
                return ""
            end tell
            """

            let probeResult = await scriptRunner.run(probeScript)
            recordPermissionState(probeResult, for: source)
            if probeResult.isPermissionDenied {
                lastBrowserTabCache.removeValue(forKey: source)
                return nil
            }

            if let raw = probeResult.stringValue, !raw.isEmpty {
                let parts = raw.components(separatedBy: sep)
                if parts.count >= 5 {
                    let urlString = parts[0]
                    let cleanTitle = YouTubeParser.cleanTabTitle(parts[1])
                    if !cleanTitle.isEmpty, cleanTitle.lowercased() != "youtube" {
                        let wIdx = Int(parts[2]) ?? cached.windowIndex
                        let tIdx = Int(parts[3]) ?? cached.tabIndex
                        let isCur = parts[4] == "1"
                        let playback = await queryBrowserPlaybackInfo(source: source, windowIndex: wIdx, tabIndex: tIdx)
                        cachedProbePlayback = (wIdx, tIdx, playback)
                        let item = makeBrowserMediaItem(
                            source: source,
                            urlString: urlString,
                            cleanTitle: cleanTitle,
                            windowIndex: wIdx,
                            tabIndex: tIdx,
                            isCurrentTab: isCur,
                            playback: playback
                        )
                        if playback.isPlaying == true || isCur {
                            lastBrowserTabCache[source] = CachedBrowserTab(windowIndex: wIdx, tabIndex: tIdx)
                            return item
                        }
                        cachedProbeItem = item
                    }
                }
            } else {
                lastBrowserTabCache.removeValue(forKey: source)
            }
        }

        let script: String
        if source == .safari {
            script = """
            tell application "Safari"
                if (count of windows) is 0 then return ""
                set wIdx to 1
                set foundFallback to ""
                repeat with w in windows
                    set tIdx to 1
                    repeat with t in tabs of w
                        set u to ""
                        try
                            set u to URL of t
                        end try
                        if u contains "youtube.com/watch" or u contains "youtube.com/shorts" or u contains "music.youtube.com" or u contains "youtu.be/" then
                            set ttl to ""
                            try
                                set ttl to name of t
                            end try
                            set isCur to "0"
                            if tIdx is (index of current tab of w) and wIdx is 1 then set isCur to "1"
                            set entry to u & "\(sep)" & ttl & "\(sep)" & (wIdx as string) & "\(sep)" & (tIdx as string) & "\(sep)" & isCur
                            if isCur is "1" then return entry
                            if foundFallback is "" then set foundFallback to entry
                        end if
                        set tIdx to tIdx + 1
                    end repeat
                    set wIdx to wIdx + 1
                end repeat
                return foundFallback
            end tell
            """
        } else {
            script = """
            tell application "\(appName)"
                if (count of windows) is 0 then return ""
                set wIdx to 1
                set foundFallback to ""
                repeat with w in windows
                    set tIdx to 1
                    set activeIdx to active tab index of w
                    repeat with t in tabs of w
                        set u to ""
                        try
                            set u to URL of t
                        end try
                        if u contains "youtube.com/watch" or u contains "youtube.com/shorts" or u contains "music.youtube.com" or u contains "youtu.be/" then
                            set ttl to ""
                            try
                                set ttl to title of t
                            end try
                            set isCur to "0"
                            if tIdx is activeIdx and wIdx is 1 then set isCur to "1"
                            set entry to u & "\(sep)" & ttl & "\(sep)" & (wIdx as string) & "\(sep)" & (tIdx as string) & "\(sep)" & isCur
                            if isCur is "1" then return entry
                            if foundFallback is "" then set foundFallback to entry
                        end if
                        set tIdx to tIdx + 1
                    end repeat
                    set wIdx to wIdx + 1
                end repeat
                return foundFallback
            end tell
            """
        }

        let result = await scriptRunner.run(script)
        recordPermissionState(result, for: source)
        guard let raw = result.stringValue, !raw.isEmpty else {
            if cachedProbeItem == nil {
                lastBrowserTabCache.removeValue(forKey: source)
            }
            return cachedProbeItem
        }

        let parts = raw.components(separatedBy: sep)
        guard parts.count >= 5 else { return cachedProbeItem }

        let urlString = parts[0]
        let cleanTitle = YouTubeParser.cleanTabTitle(parts[1])
        guard !cleanTitle.isEmpty, cleanTitle.lowercased() != "youtube" else {
            if cachedProbeItem == nil {
                lastBrowserTabCache.removeValue(forKey: source)
            }
            return cachedProbeItem
        }

        let wIdx = Int(parts[2]) ?? 1
        let tIdx = Int(parts[3]) ?? 1
        lastBrowserTabCache[source] = CachedBrowserTab(windowIndex: wIdx, tabIndex: tIdx)

        // Probe live playback state, currentTime, and duration via JS when browser JS Apple Events are enabled.
        let playback: BrowserPlaybackInfo
        if let probed = cachedProbePlayback, probed.windowIndex == wIdx, probed.tabIndex == tIdx {
            playback = probed.info
        } else {
            playback = await queryBrowserPlaybackInfo(source: source, windowIndex: wIdx, tabIndex: tIdx)
        }

        return makeBrowserMediaItem(
            source: source,
            urlString: urlString,
            cleanTitle: cleanTitle,
            windowIndex: wIdx,
            tabIndex: tIdx,
            isCurrentTab: parts[4] == "1",
            playback: playback
        )
    }

    private func makeBrowserMediaItem(
        source: MediaSource,
        urlString: String,
        cleanTitle: String,
        windowIndex: Int,
        tabIndex: Int,
        isCurrentTab: Bool,
        playback: BrowserPlaybackInfo
    ) -> MediaItem {
        let videoID = YouTubeParser.extractVideoID(from: urlString)
        let thumbnailURL = videoID.flatMap(YouTubeParser.thumbnailURL(forVideoID:))
        let isPlaying = playback.isPlaying ?? isCurrentTab
        let duration = playback.duration
        let elapsed = playback.elapsed

        return MediaItem(
            title: cleanTitle,
            subtitle: urlString.contains("music.youtube.com") ? "YouTube Music · \(source.shortName)" : "Now playing in \(source.shortName)",
            source: source,
            isPlaying: isPlaying,
            duration: duration,
            elapsed: elapsed,
            artworkURL: thumbnailURL,
            sourceURL: URL(string: urlString),
            canSeek: duration > 0,
            tabWindowIndex: windowIndex,
            tabIndex: tabIndex
        )
    }

    private struct BrowserPlaybackInfo {
        var isPlaying: Bool?
        var elapsed: TimeInterval = 0
        var duration: TimeInterval = 0
    }

    private enum BrowserVideoAction {
        case togglePlay, next, previous

        var javascript: String {
            switch self {
            case .togglePlay:
                return "(function(){const v=document.querySelector('video'); if(!v) return 'none'; if(v.paused){v.play();return 'playing';} else {v.pause();return 'paused';}})()"
            case .next:
                return "(function(){const b=document.querySelector('.ytp-next-button'); if(b){b.click();return 'ok';} return 'none';})()"
            case .previous:
                return "(function(){const v=document.querySelector('video'); if(v && v.currentTime>3){v.currentTime=0;return 'ok';} const b=document.querySelector('.ytp-prev-button'); if(b && b.getAttribute('aria-disabled')!=='true'){b.click();return 'ok';} if(v){v.currentTime=0;return 'ok';} return 'none';})()"
            }
        }
    }

    private func queryBrowserPlaybackInfo(source: MediaSource, windowIndex: Int, tabIndex: Int) async -> BrowserPlaybackInfo {
        let js = "(function(){const v=document.querySelector('video'); if(!v) return 'none'; const s=v.paused?'paused':'playing'; const c=isFinite(v.currentTime)?v.currentTime:0; const d=isFinite(v.duration)?v.duration:0; return s+'|'+c.toFixed(1)+'|'+d.toFixed(1);})()"
        guard let output = await runJavaScript(js, in: source, windowIndex: windowIndex, tabIndex: tabIndex),
              output != "none" else {
            return BrowserPlaybackInfo()
        }
        let comps = output.split(separator: "|", omittingEmptySubsequences: false)
        guard comps.count >= 3 else {
            return BrowserPlaybackInfo()
        }
        let isPlaying = (comps[0] == "playing") ? true : ((comps[0] == "paused") ? false : nil)
        let elapsed = Double(comps[1]) ?? 0
        let duration = Double(comps[2]) ?? 0
        return BrowserPlaybackInfo(isPlaying: isPlaying, elapsed: max(0, elapsed), duration: max(0, duration))
    }

    private func executeBrowserVideoAction(source: MediaSource, action: BrowserVideoAction, item: MediaItem) async -> Bool {
        guard let wIdx = item.tabWindowIndex, let tIdx = item.tabIndex else { return false }
        let output = await runJavaScript(action.javascript, in: source, windowIndex: wIdx, tabIndex: tIdx)
        return output != nil && output != "none"
    }

    private func runJavaScript(_ js: String, in source: MediaSource, windowIndex: Int, tabIndex: Int) async -> String? {
        let escaped = js.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        let script: String
        switch source {
        case .safari:
            script = #"tell application "Safari" to do JavaScript "\#(escaped)" in tab \#(tabIndex) of window \#(windowIndex)"#
        case .brave:
            script = #"tell application "Brave Browser" to execute tab \#(tabIndex) of window \#(windowIndex) javascript "\#(escaped)""#
        case .chrome:
            script = #"tell application "Google Chrome" to execute tab \#(tabIndex) of window \#(windowIndex) javascript "\#(escaped)""#
        default:
            return nil
        }

        let result = await scriptRunner.run(script)
        if isJavaScriptDisabledError(result) {
            jsDisabledSources.insert(source)
            return nil
        }
        if result.errorCode == nil, result.errorMessage == nil, let value = result.stringValue {
            jsDisabledSources.remove(source)
            return value
        }
        return result.stringValue
    }

    private func isJavaScriptDisabledError(_ result: AppleScriptResult) -> Bool {
        if result.errorCode == -1743 {
            return true
        }
        guard let message = result.errorMessage?.lowercased() else { return false }
        if message.contains("allow javascript from apple events")
            || message.contains("javascript from apple events")
            || message.contains("executing javascript through applescript is turned off")
            || message.contains("javascript through applescript") {
            return true
        }
        if message.contains("javascript") && (
            message.contains("turned off")
                || message.contains("disabled")
                || message.contains("not enabled")
                || message.contains("develop menu")
        ) {
            return true
        }
        return false
    }

    private func focusBrowserTab(source: MediaSource, windowIndex: Int, tabIndex: Int) async {
        let script: String
        switch source {
        case .safari:
            script = """
            tell application "Safari"
                activate
                set index of window \(windowIndex) to 1
                set current tab of window 1 to tab \(tabIndex) of window 1
            end tell
            """
        case .brave:
            script = """
            tell application "Brave Browser"
                activate
                set active tab index of window \(windowIndex) to \(tabIndex)
                set index of window \(windowIndex) to 1
            end tell
            """
        case .chrome:
            script = """
            tell application "Google Chrome"
                activate
                set active tab index of window \(windowIndex) to \(tabIndex)
                set index of window \(windowIndex) to 1
            end tell
            """
        default:
            return
        }
        _ = await scriptRunner.run(script)
    }

    private func recordPermissionState(_ result: AppleScriptResult, for source: MediaSource) {
        if result.isPermissionDenied {
            permissionWarnings[source] = "Automation permission denied for \(source.shortName). Enable it in System Settings → Privacy & Security → Automation."
        } else {
            permissionWarnings.removeValue(forKey: source)
        }
    }

    private func updateArtwork(for item: MediaItem?) async {
        guard let item else {
            artworkImage = nil
            lastArtworkKey = nil
            return
        }

        if let url = item.artworkURL {
            let key = url.absoluteString
            if lastArtworkKey == key, artworkImage != nil { return }
            lastArtworkKey = key

            if let cached = artworkCache.object(forKey: key as NSString) {
                artworkImage = cached
                return
            }

            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                if let img = NSImage(data: data), lastArtworkKey == key {
                    artworkCache.setObject(img, forKey: key as NSString)
                    artworkImage = img
                }
            } catch {
                if lastArtworkKey == key {
                    artworkImage = nil
                }
            }
            return
        }

        // Apple Music exposes raw artwork bytes via AppleScript.
        if item.source == .appleMusic {
            let key = "music:\(item.title):\(item.subtitle)"
            if lastArtworkKey == key, artworkImage != nil { return }
            lastArtworkKey = key
            if let cached = artworkCache.object(forKey: key as NSString) {
                artworkImage = cached
                return
            }
            if let img = await fetchAppleMusicArtwork(), lastArtworkKey == key {
                artworkCache.setObject(img, forKey: key as NSString)
                artworkImage = img
            } else if lastArtworkKey == key {
                artworkImage = nil
            }
            return
        }

        lastArtworkKey = nil
        artworkImage = nil
    }

    private func fetchAppleMusicArtwork() async -> NSImage? {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("glassnotch_music_art_\(UUID().uuidString).jpg")
        let tempPath = tempURL.path
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        defer {
            try? FileManager.default.removeItem(at: tempURL)
        }
        let script = """
        tell application "Music"
            if (count of artworks of current track) is 0 then return ""
            set artData to raw data of artwork 1 of current track
        end tell
        set fPath to POSIX file "\(tempPath)"
        set fRef to missing value
        try
            set fRef to open for access fPath with write permission
            set eof fRef to 0
            write artData to fRef
            close access fRef
            return "\(tempPath)"
        on error
            if fRef is not missing value then
                try
                    close access fRef
                end try
            end if
            return ""
        end try
        """
        let result = await scriptRunner.run(script)
        guard let path = result.stringValue, !path.isEmpty,
              let data = try? Data(contentsOf: tempURL) else {
            return nil
        }
        return NSImage(data: data)
    }
}
