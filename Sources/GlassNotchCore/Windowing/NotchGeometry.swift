import AppKit
import CoreGraphics

public struct ScreenMetrics: Equatable, Sendable {
    public let frame: CGRect
    public let safeAreaTop: CGFloat
    public let auxiliaryTopLeftWidth: CGFloat?
    public let auxiliaryTopRightWidth: CGFloat?

    public init(
        frame: CGRect,
        safeAreaTop: CGFloat,
        auxiliaryTopLeftWidth: CGFloat? = nil,
        auxiliaryTopRightWidth: CGFloat? = nil
    ) {
        self.frame = frame
        self.safeAreaTop = safeAreaTop
        self.auxiliaryTopLeftWidth = auxiliaryTopLeftWidth
        self.auxiliaryTopRightWidth = auxiliaryTopRightWidth
    }

    @MainActor
    public init(screen: NSScreen) {
        self.init(
            frame: screen.frame,
            safeAreaTop: screen.safeAreaInsets.top,
            auxiliaryTopLeftWidth: screen.auxiliaryTopLeftArea?.width,
            auxiliaryTopRightWidth: screen.auxiliaryTopRightArea?.width
        )
    }
}

public struct NotchGeometry: Equatable, Sendable {
    public static let defaultExpandedWidth: CGFloat = 560
    public static let mediaExpandedHeight: CGFloat = 204
    public static let tallExpandedHeight: CGFloat = 236
    public static let pillFallbackHeight: CGFloat = 34
    public static let pillTopMargin: CGFloat = 6
    public static let shadowMarginX: CGFloat = 34
    public static let shadowMarginBottom: CGFloat = 46
    public static let wingWidth: CGFloat = 54
    public static let compactPillWidth: CGFloat = 224
    public static let topEarRadius: CGFloat = 14
    public static let closedEarRadius: CGFloat = 9

    public let hasPhysicalNotch: Bool
    public let notchWidth: CGFloat
    public let notchHeight: CGFloat
    public let topOffset: CGFloat
    public let screenFrame: CGRect

    public init(metrics: ScreenMetrics) {
        self.screenFrame = metrics.frame

        if metrics.safeAreaTop > 0,
           let leftW = metrics.auxiliaryTopLeftWidth,
           let rightW = metrics.auxiliaryTopRightWidth,
           metrics.frame.width - leftW - rightW > 80 {
            self.hasPhysicalNotch = true
            self.notchWidth = (metrics.frame.width - leftW - rightW).rounded() + 4
            self.notchHeight = metrics.safeAreaTop.rounded()
            self.topOffset = 0
        } else {
            self.hasPhysicalNotch = false
            self.notchWidth = Self.compactPillWidth - Self.wingWidth * 2
            self.notchHeight = Self.pillFallbackHeight
            self.topOffset = Self.pillTopMargin
        }
    }

    public var closedWidth: CGFloat {
        notchWidth + Self.wingWidth * 2
    }

    public var closedHeight: CGFloat {
        notchHeight
    }

    public var expandedWidth: CGFloat {
        max(Self.defaultExpandedWidth, closedWidth + 140)
    }

    public func expandedHeight(for tab: NotchTab) -> CGFloat {
        let base: CGFloat = (tab == .media) ? Self.mediaExpandedHeight : Self.tallExpandedHeight
        return base + (hasPhysicalNotch ? notchHeight : 0)
    }

    /// Backwards-compatible default expanded height (tallest tab).
    public var expandedHeight: CGFloat {
        expandedHeight(for: .calendar)
    }

    /// Exact tight frame for the closed notch so zero area below the menu bar is ever intercepted.
    public var closedPanelFrame: CGRect {
        let w = closedWidth + 16
        let h = closedHeight + topOffset + 4
        return CGRect(
            x: screenFrame.midX - w / 2,
            y: screenFrame.maxY - h,
            width: w,
            height: h
        )
    }

    /// Full roomy frame used ONLY while the notch is open or animating.
    public var expandedPanelFrame: CGRect {
        let w = expandedWidth + Self.shadowMarginX * 2
        let h = expandedHeight + topOffset + Self.shadowMarginBottom
        return CGRect(
            x: screenFrame.midX - w / 2,
            y: screenFrame.maxY - h,
            width: w,
            height: h
        )
    }

    public var panelWidth: CGFloat { expandedPanelFrame.width }
    public var panelHeight: CGFloat { expandedPanelFrame.height }
    public var panelFrame: CGRect { expandedPanelFrame }

    public func hitRectInPanel(isExpanded: Bool, tab: NotchTab = .media, currentPanelFrame: CGRect? = nil) -> CGRect {
        let frame = currentPanelFrame ?? (isExpanded ? expandedPanelFrame : closedPanelFrame)
        let contentW = isExpanded ? expandedWidth : closedWidth
        let contentH = isExpanded ? expandedHeight(for: tab) : closedHeight
        return CGRect(
            x: (frame.width - contentW) / 2,
            y: frame.height - topOffset - contentH,
            width: contentW,
            height: contentH
        )
    }

    /// Screen-coordinate rect for global mouse hit-testing (independent of current NSPanel size).
    public func screenHitRect(isExpanded: Bool, tab: NotchTab = .media) -> CGRect {
        let w = isExpanded ? expandedWidth : closedWidth
        let h = isExpanded ? expandedHeight(for: tab) : closedHeight
        return CGRect(
            x: screenFrame.midX - w / 2,
            y: screenFrame.maxY - topOffset - h,
            width: w,
            height: h
        )
    }

    public static func selectTargetScreen(from screens: [NSScreen], allowExternalFallback: Bool) -> NSScreen? {
        if let notched = screens.first(where: { $0.safeAreaInsets.top > 0 }) {
            return notched
        }
        guard allowExternalFallback else { return nil }
        return NSScreen.main ?? screens.first
    }
}
