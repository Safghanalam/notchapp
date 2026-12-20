import AppKit
import SwiftUI

@MainActor
public final class NotchWindowController: NSObject {
    public let panel: NotchPanel
    private let viewModel: NotchViewModel
    private let hostingView: NotchHostingView
    private var screenObserver: NSObjectProtocol?
    private var activeSpaceObserver: NSObjectProtocol?
    private var keyMonitor: Any?
    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var fullscreenTimer: Timer?
    private var isPanelExpandedSize = false
    private var didClickInsideWhileExpanded = false

    public init(viewModel: NotchViewModel) {
        self.viewModel = viewModel
        let initialGeometry = Self.computeGeometry(allowExternal: viewModel.settings.showOnExternalDisplays)
            ?? NotchGeometry(metrics: ScreenMetrics(frame: NSRect(x: 0, y: 0, width: 1440, height: 900), safeAreaTop: 0))
        viewModel.updateGeometry(initialGeometry)

        // Start strictly sized to the tiny closed notch strip so zero screen area below is blocked!
        self.panel = NotchPanel(contentRect: initialGeometry.closedPanelFrame)
        self.hostingView = NotchHostingView(viewModel: viewModel)
        super.init()

        viewModel.onPrepareForExpand = { [weak self] in
            self?.setPanelSize(expanded: true)
        }
        viewModel.onFinishedCollapse = { [weak self] in
            self?.setPanelSize(expanded: false)
        }

        hostingView.frame = NSRect(origin: .zero, size: initialGeometry.closedPanelFrame.size)
        hostingView.autoresizingMask = [.width, .height]
        panel.contentView = hostingView
        panel.orderFrontRegardless()

        updateScreenPlacement()
        installObservers()
    }

    isolated deinit {
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
        if let activeSpaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(activeSpaceObserver)
        }
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
        }
        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
        }
        if let localMouseMonitor {
            NSEvent.removeMonitor(localMouseMonitor)
        }
        fullscreenTimer?.invalidate()
    }

    public func setPanelSize(expanded: Bool) {
        if !expanded {
            didClickInsideWhileExpanded = false
            releaseKeyFocus()
        }
        guard isPanelExpandedSize != expanded else { return }
        isPanelExpandedSize = expanded
        let targetFrame = expanded ? viewModel.geometry.expandedPanelFrame : viewModel.geometry.closedPanelFrame
        panel.setFrame(targetFrame, display: true)
    }

    public func updateScreenPlacement() {
        guard let targetScreen = NotchGeometry.selectTargetScreen(
            from: NSScreen.screens,
            allowExternalFallback: viewModel.settings.showOnExternalDisplays
        ) else {
            panel.orderOut(nil)
            return
        }

        let geometry = NotchGeometry(metrics: ScreenMetrics(screen: targetScreen))
        viewModel.updateGeometry(geometry)
        isPanelExpandedSize = viewModel.isExpanded
        let targetFrame = viewModel.isExpanded ? geometry.expandedPanelFrame : geometry.closedPanelFrame
        panel.setFrame(targetFrame, display: true)
        if !panel.isVisible {
            panel.orderFrontRegardless()
        }
        updateFullscreenTimer()
        updateFullscreenVisibility()
    }

    public func updateFullscreenTimer() {
        if viewModel.settings.hideInFullscreen {
            guard fullscreenTimer == nil else { return }
            fullscreenTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    self?.updateFullscreenVisibility()
                }
            }
        } else {
            fullscreenTimer?.invalidate()
            fullscreenTimer = nil
        }
    }

    public func revealPanel() {
        updateScreenPlacement()
        panel.orderFrontRegardless()
    }

    private static func computeGeometry(allowExternal: Bool) -> NotchGeometry? {
        guard let screen = NotchGeometry.selectTargetScreen(from: NSScreen.screens, allowExternalFallback: allowExternal) else {
            return nil
        }
        return NotchGeometry(metrics: ScreenMetrics(screen: screen))
    }

    private func installObservers() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.updateScreenPlacement()
            }
        }

        activeSpaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.updateFullscreenVisibility()
            }
        }

        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDown, .rightMouseDown]) { [weak self] event in
            Task { @MainActor in
                self?.handlePointerEvent(type: event.type, screenPoint: NSEvent.mouseLocation)
            }
        }

        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDown, .rightMouseDown]) { [weak self] event in
            Task { @MainActor in
                self?.handlePointerEvent(type: event.type, screenPoint: NSEvent.mouseLocation)
            }
            return event
        }

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            guard event.window === self.panel, self.viewModel.isExpanded else { return event }
            if event.keyCode == 49, self.viewModel.selectedTab == .files {
                if self.viewModel.fileShelf.previewSelectedOrFirst() {
                    return nil
                }
            }
            if event.keyCode == 53 {
                self.didClickInsideWhileExpanded = false
                self.releaseKeyFocus()
                self.viewModel.collapseImmediately()
                return nil
            }
            return event
        }
    }

    private func acquireKeyFocusIfAppropriate() {
        guard viewModel.isExpanded else { return }
        if !panel.allowKeyFocus {
            panel.allowKeyFocus = true
        }
        if !panel.isKeyWindow {
            panel.makeKey()
        }
    }

    private func releaseKeyFocus() {
        if panel.isKeyWindow {
            panel.resignKey()
        }
        panel.allowKeyFocus = false
    }

    private func handlePointerEvent(type: NSEvent.EventType, screenPoint: NSPoint) {
        let activeScreenRect = viewModel.geometry.screenHitRect(
            isExpanded: viewModel.isExpanded,
            tab: viewModel.selectedTab
        ).insetBy(dx: -4, dy: -4)

        let isInside = activeScreenRect.contains(screenPoint)

        switch type {
        case .mouseMoved:
            viewModel.setHovering(isInside)
            if !viewModel.isExpanded {
                if panel.allowKeyFocus || panel.isKeyWindow {
                    didClickInsideWhileExpanded = false
                    releaseKeyFocus()
                }
            } else if isInside && viewModel.selectedTab == .files {
                acquireKeyFocusIfAppropriate()
            } else if !isInside && !didClickInsideWhileExpanded && (panel.allowKeyFocus || panel.isKeyWindow) {
                releaseKeyFocus()
            }
        case .leftMouseDown, .rightMouseDown:
            if isInside && viewModel.isExpanded {
                didClickInsideWhileExpanded = true
                acquireKeyFocusIfAppropriate()
            } else if !isInside && viewModel.isExpanded {
                didClickInsideWhileExpanded = false
                releaseKeyFocus()
                if !viewModel.isPinned {
                    viewModel.collapseImmediately()
                }
            }
        default:
            break
        }
    }

    private func updateFullscreenVisibility() {
        guard viewModel.settings.hideInFullscreen else {
            if !panel.isVisible {
                panel.orderFrontRegardless()
            }
            return
        }

        let targetFrame = viewModel.geometry.screenFrame
        let isFullscreenAppCovering = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            .flatMap { $0 as? [[String: Any]] }?
            .contains { info in
                guard let layer = info[kCGWindowLayer as String] as? Int, layer == 0,
                      let ownerPID = info[kCGWindowOwnerPID as String] as? pid_t,
                      ownerPID != ProcessInfo.processInfo.processIdentifier,
                      let boundsDict = info[kCGWindowBounds as String] as? [String: CGFloat],
                      let w = boundsDict["Width"],
                      let h = boundsDict["Height"],
                      let x = boundsDict["X"],
                      let y = boundsDict["Y"] else {
                    return false
                }
                let matchesSize = abs(w - targetFrame.width) < 4 && abs(h - targetFrame.height) < 4
                let owner = NSRunningApplication(processIdentifier: ownerPID)
                let isFinder = owner?.bundleIdentifier == "com.apple.finder"
                return matchesSize && !isFinder && x >= targetFrame.minX - 2 && y >= -2
            } ?? false

        if isFullscreenAppCovering && !viewModel.isExpanded && !viewModel.isDragTargeted {
            panel.orderOut(nil)
        } else if !panel.isVisible {
            panel.orderFrontRegardless()
        }
    }
}

/// Container NSView hosting the SwiftUI notch view and accepting Finder drag-hover right on the notch.
@MainActor
final class NotchHostingView: NSView {
    private let viewModel: NotchViewModel
    private let swiftUIHost: NSHostingView<NotchContainerView>
    private var trackingArea: NSTrackingArea?

    init(viewModel: NotchViewModel) {
        self.viewModel = viewModel
        self.swiftUIHost = NSHostingView(rootView: NotchContainerView(viewModel: viewModel))
        super.init(frame: .zero)

        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor

        swiftUIHost.translatesAutoresizingMaskIntoConstraints = false
        addSubview(swiftUIHost)
        NSLayoutConstraint.activate([
            swiftUIHost.leadingAnchor.constraint(equalTo: leadingAnchor),
            swiftUIHost.trailingAnchor.constraint(equalTo: trailingAnchor),
            swiftUIHost.topAnchor.constraint(equalTo: topAnchor),
            swiftUIHost.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        registerForDraggedTypes([.fileURL, .URL])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let hitRect = viewModel.geometry.hitRectInPanel(
            isExpanded: viewModel.isExpanded,
            tab: viewModel.selectedTab,
            currentPanelFrame: bounds
        )
        guard hitRect.insetBy(dx: -4, dy: -4).contains(point) else {
            return nil
        }
        return super.hitTest(point)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        if sender.draggingSource is ShelfDragSourceView {
            return []
        }
        viewModel.handleDragEntered()
        return .copy
    }

    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        if sender.draggingSource is ShelfDragSourceView {
            return []
        }
        viewModel.handleDragEntered()
        return .copy
    }

    override func draggingExited(_ sender: (any NSDraggingInfo)?) {
        if sender?.draggingSource is ShelfDragSourceView {
            return
        }
        viewModel.handleDragExited()
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        if sender.draggingSource is ShelfDragSourceView {
            return false
        }
        let pasteboard = sender.draggingPasteboard
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        guard let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL], !urls.isEmpty else {
            viewModel.handleDragExited()
            return false
        }
        viewModel.fileShelf.add(urls: urls)
        viewModel.handleDragCompleted()
        return true
    }
}
