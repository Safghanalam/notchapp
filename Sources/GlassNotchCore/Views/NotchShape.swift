import SwiftUI

/// Smooth continuous-corner silhouette matching the MacBook hardware notch with fluid cubic concave ears.
public struct NotchShape: Shape {
    public var topCornerRadius: CGFloat
    public var bottomCornerRadius: CGFloat

    public init(topCornerRadius: CGFloat = 12, bottomCornerRadius: CGFloat = 30) {
        self.topCornerRadius = topCornerRadius
        self.bottomCornerRadius = bottomCornerRadius
    }

    public var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topCornerRadius, bottomCornerRadius) }
        set {
            topCornerRadius = newValue.first
            bottomCornerRadius = newValue.second
        }
    }

    public func path(in rect: CGRect) -> Path {
        var path = Path()
        let tr = min(topCornerRadius, rect.height / 2, rect.width / 4)
        let br = min(bottomCornerRadius, (rect.height - tr) * 0.65, (rect.width - tr * 2) * 0.5)
        // Smooth squircle control factor for organic Apple-style curvature.
        let topCtrl = tr * 0.56
        let botCtrl = br * 0.60

        path.move(to: CGPoint(x: rect.minX, y: rect.minY))

        // Left concave ear sweeping down into the side wall
        path.addCurve(
            to: CGPoint(x: rect.minX + tr, y: rect.minY + tr),
            control1: CGPoint(x: rect.minX + topCtrl, y: rect.minY),
            control2: CGPoint(x: rect.minX + tr, y: rect.minY + tr - topCtrl)
        )

        // Left side edge
        path.addLine(to: CGPoint(x: rect.minX + tr, y: rect.maxY - br))

        // Bottom-left continuous rounded corner
        path.addCurve(
            to: CGPoint(x: rect.minX + tr + br, y: rect.maxY),
            control1: CGPoint(x: rect.minX + tr, y: rect.maxY - br + botCtrl),
            control2: CGPoint(x: rect.minX + tr + br - botCtrl, y: rect.maxY)
        )

        // Bottom edge
        path.addLine(to: CGPoint(x: rect.maxX - tr - br, y: rect.maxY))

        // Bottom-right continuous rounded corner
        path.addCurve(
            to: CGPoint(x: rect.maxX - tr, y: rect.maxY - br),
            control1: CGPoint(x: rect.maxX - tr - br + botCtrl, y: rect.maxY),
            control2: CGPoint(x: rect.maxX - tr, y: rect.maxY - br + botCtrl)
        )

        // Right side edge
        path.addLine(to: CGPoint(x: rect.maxX - tr, y: rect.minY + tr))

        // Right concave ear sweeping out to the top edge
        path.addCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control1: CGPoint(x: rect.maxX - tr, y: rect.minY + tr - topCtrl),
            control2: CGPoint(x: rect.maxX - topCtrl, y: rect.minY)
        )

        path.closeSubpath()
        return path
    }
}
