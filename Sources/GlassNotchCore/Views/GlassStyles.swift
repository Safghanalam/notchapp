import SwiftUI

/// Tactile spring bounce style for all Liquid Glass buttons without needing @State macros.
public struct GlassSpringButtonStyle: ButtonStyle {
    public var pressedScale: CGFloat

    public init(pressedScale: CGFloat = 0.88) {
        self.pressedScale = pressedScale
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1.0)
            .brightness(configuration.isPressed ? 0.08 : 0.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.62), value: configuration.isPressed)
    }
}

/// Staggered reveal animation simulating content flowing out of (and tucking back into) the notch with liquid bounce.
public struct NotchRevealModifier: ViewModifier {
    let isVisible: Bool
    let delay: Double
    let offsetY: CGFloat
    let scale: CGFloat

    public func body(content: Content) -> some View {
        content
            .opacity(isVisible ? 1 : 0)
            .scaleEffect(isVisible ? 1.0 : scale, anchor: .top)
            .offset(y: isVisible ? 0 : offsetY)
            .blur(radius: isVisible ? 0 : 6)
            .animation(
                isVisible
                    ? .spring(response: 0.46, dampingFraction: 0.66, blendDuration: 0.08).delay(delay)
                    : .spring(response: 0.24, dampingFraction: 0.88),
                value: isVisible
            )
    }
}

public extension View {
    func notchReveal(
        _ isVisible: Bool,
        delay: Double = 0.0,
        offsetY: CGFloat = -10,
        scale: CGFloat = 0.93
    ) -> some View {
        modifier(NotchRevealModifier(isVisible: isVisible, delay: delay, offsetY: offsetY, scale: scale))
    }
}
