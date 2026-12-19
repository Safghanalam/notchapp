import AppKit
import Foundation
import Observation

@MainActor
@Observable
public final class NotchViewModel {
    public let settings: AppSettings
    public let media: MediaController
    public let calendar: CalendarManager
    public let fileShelf: FileShelfManager
    public let launchAtLogin: LaunchAtLoginManager

    public private(set) var geometry: NotchGeometry
    public var isExpanded: Bool = false
    public var isContentRevealed: Bool = false
    public var isHovering: Bool = false
    public var isDragTargeted: Bool = false
    public var isPinned: Bool = false
    public var selectedTab: NotchTab

    public var onOpenSettings: (() -> Void)?
    public var onPrepareForExpand: (() -> Void)?
    public var onFinishedCollapse: (() -> Void)?

    private var openTask: Task<Void, Never>?
    private var closeTask: Task<Void, Never>?
    private var revealTask: Task<Void, Never>?
    private var collapseTask: Task<Void, Never>?
    private var shrinkPanelTask: Task<Void, Never>?
    private var userManuallySelectedTab = false

    public init(settings: AppSettings = AppSettings()) {
        self.settings = settings
        self.media = MediaController(settings: settings)
        self.calendar = CalendarManager(settings: settings)
        self.fileShelf = FileShelfManager()
        self.launchAtLogin = LaunchAtLoginManager()
        self.selectedTab = settings.lastSelectedTab
        self.geometry = NotchGeometry(
            metrics: ScreenMetrics(frame: CGRect(x: 0, y: 0, width: 1440, height: 900), safeAreaTop: 0)
        )
    }

    public func startServices() {
        media.start()
    }

    public func stopServices() {
        media.stop()
    }

    public func updateGeometry(_ geometry: NotchGeometry) {
        self.geometry = geometry
    }

    public func selectTab(_ tab: NotchTab, manual: Bool = true) {
        selectedTab = tab
        if manual {
            userManuallySelectedTab = true
            settings.lastSelectedTab = tab
        }
    }

    public func setHovering(_ hovering: Bool) {
        guard isHovering != hovering else { return }
        isHovering = hovering

        if hovering {
            closeTask?.cancel()
            guard settings.expandOnHover, !isExpanded else { return }
            openTask?.cancel()
            let delay = settings.hoverOpenDelay
            openTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled, let self, self.isHovering else { return }
                self.expand()
            }
        } else {
            openTask?.cancel()
            guard isExpanded, !isPinned, !isDragTargeted else { return }
            closeTask?.cancel()
            let delay = settings.hoverCloseDelay
            closeTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled, let self, !self.isHovering, !self.isPinned, !self.isDragTargeted else { return }
                self.collapseImmediately()
            }
        }
    }

    public func expand(to tab: NotchTab? = nil) {
        openTask?.cancel()
        closeTask?.cancel()
        collapseTask?.cancel()
        revealTask?.cancel()
        shrinkPanelTask?.cancel()

        if let tab {
            selectTab(tab, manual: false)
        } else if !userManuallySelectedTab {
            if media.currentItem?.isPlaying == true {
                selectedTab = .media
            } else if fileShelf.itemCount > 0 {
                selectedTab = .files
            } else {
                selectedTab = settings.lastSelectedTab
            }
        }

        // Grow the NSPanel to its roomy expanded frame FIRST so the very first animation
        // frame of the bounce-out renders smoothly with zero clipping or hitch.
        onPrepareForExpand?()

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isExpanded = true
            self.revealTask = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(35))
                guard !Task.isCancelled, let self, self.isExpanded else { return }
                self.isContentRevealed = true
            }
        }
    }

    public func collapseImmediately() {
        openTask?.cancel()
        closeTask?.cancel()
        revealTask?.cancel()
        collapseTask?.cancel()
        shrinkPanelTask?.cancel()

        // Tuck content and shell back into the hardware notch together for one fluid motion.
        isContentRevealed = false
        isExpanded = false

        shrinkPanelTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(480))
            guard !Task.isCancelled, let self, !self.isExpanded else { return }
            self.onFinishedCollapse?()
        }
    }

    public func toggleExpanded() {
        if isExpanded {
            collapseImmediately()
        } else {
            expand()
        }
    }

    public func togglePin() {
        isPinned.toggle()
    }

    public func handleDragEntered() {
        closeTask?.cancel()
        collapseTask?.cancel()
        isDragTargeted = true
        if !isExpanded || selectedTab != .files {
            selectedTab = .files
            expand(to: .files)
        }
    }

    public func handleDragExited() {
        isDragTargeted = false
        if !isHovering && !isPinned && isExpanded {
            closeTask?.cancel()
            closeTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(0.35))
                guard !Task.isCancelled, let self, !self.isHovering, !self.isDragTargeted, !self.isPinned else { return }
                self.collapseImmediately()
            }
        }
    }

    public func handleDragCompleted() {
        isDragTargeted = false
        selectedTab = .files
        isExpanded = true
    }

    public func openSettings() {
        onOpenSettings?()
    }
}
