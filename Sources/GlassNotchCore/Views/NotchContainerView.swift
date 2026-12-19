import SwiftUI

public struct NotchContainerView: View {
    let viewModel: NotchViewModel

    public init(viewModel: NotchViewModel) {
        self.viewModel = viewModel
    }

    private var currentWidth: CGFloat {
        viewModel.isExpanded ? viewModel.geometry.expandedWidth : viewModel.geometry.closedWidth
    }

    private var currentHeight: CGFloat {
        viewModel.isExpanded
            ? viewModel.geometry.expandedHeight(for: viewModel.selectedTab)
            : viewModel.geometry.closedHeight
    }

    private var topEar: CGFloat {
        viewModel.isExpanded ? NotchGeometry.topEarRadius : NotchGeometry.closedEarRadius
    }

    private var bottomRadius: CGFloat {
        viewModel.isExpanded ? 28 : 14
    }

    private var morphAnimation: Animation {
        viewModel.isExpanded
            ? .spring(response: 0.48, dampingFraction: 0.65, blendDuration: 0.08)
            : .spring(response: 0.34, dampingFraction: 0.78, blendDuration: 0.06)
    }

    public var body: some View {
        ZStack(alignment: .top) {
            Color.clear

            shellView
                .frame(width: currentWidth, height: currentHeight, alignment: .top)
                .padding(.top, viewModel.geometry.topOffset)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea()
        .animation(morphAnimation, value: viewModel.isExpanded)
        .animation(.spring(response: 0.34, dampingFraction: 0.82), value: viewModel.selectedTab)
        .animation(.spring(response: 0.22, dampingFraction: 0.74), value: viewModel.isHovering)
        .animation(.easeOut(duration: 0.16), value: viewModel.isDragTargeted)
    }

    @ViewBuilder
    private var shellView: some View {
        if viewModel.geometry.hasPhysicalNotch {
            let shape = NotchShape(topCornerRadius: topEar, bottomCornerRadius: bottomRadius)
            notchContent
                .background { shellBackground(using: shape) }
                .clipShape(shape)
                .overlay { shellRim(using: shape) }
                .compositingGroup()
                .shadow(
                    color: .black.opacity(viewModel.isExpanded ? 0.50 : 0.0),
                    radius: viewModel.isExpanded ? 18 : 0,
                    y: viewModel.isExpanded ? 10 : 0
                )
        } else {
            let shape = RoundedRectangle(
                cornerRadius: viewModel.isExpanded ? 26 : viewModel.geometry.closedHeight / 2,
                style: .continuous
            )
            notchContent
                .background { shellBackground(using: shape) }
                .clipShape(shape)
                .overlay { shellRim(using: shape) }
                .compositingGroup()
                .shadow(
                    color: .black.opacity(viewModel.isExpanded ? 0.50 : 0.26),
                    radius: viewModel.isExpanded ? 18 : 6,
                    y: viewModel.isExpanded ? 10 : 3
                )
        }
    }

    @ViewBuilder
    private var notchContent: some View {
        ZStack(alignment: .top) {
            ClosedNotchView(viewModel: viewModel)
                .opacity(viewModel.isExpanded ? 0 : 1)
                .scaleEffect(viewModel.isExpanded ? 0.88 : 1.0, anchor: .top)
                .blur(radius: viewModel.isExpanded ? 3 : 0)
                .allowsHitTesting(!viewModel.isExpanded)

            if viewModel.isExpanded {
                ExpandedNotchView(viewModel: viewModel)
                    .transition(
                        .asymmetric(
                            insertion: .scale(scale: 0.72, anchor: .top)
                                .combined(with: .opacity)
                                .combined(with: .offset(y: -12)),
                            removal: .scale(scale: 0.74, anchor: .top)
                                .combined(with: .opacity)
                                .combined(with: .offset(y: -10))
                        )
                    )
            }
        }
    }

    @ViewBuilder
    private func shellBackground<S: Shape>(using shape: S) -> some View {
        if viewModel.isExpanded {
            ZStack {
                VisualEffectBackground(material: .hudWindow, blendingMode: .behindWindow, appearanceName: .darkAqua)
                Color.black.opacity(0.68)
                LinearGradient(
                    colors: [
                        Color.black.opacity(0.95),
                        Color.black.opacity(0.45),
                        Color.clear
                    ],
                    startPoint: .top,
                    endPoint: .init(x: 0.5, y: 0.34)
                )
            }
            .mask(shape)
        } else {
            shape.fill(Color.black)
        }
    }

    @ViewBuilder
    private func shellRim<S: InsettableShape>(using shape: S) -> some View {
        if viewModel.isDragTargeted {
            shape.strokeBorder(
                LinearGradient(
                    colors: [.cyan.opacity(0.95), .blue.opacity(0.85)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 2.0
            )
        } else if viewModel.isExpanded {
            shape.strokeBorder(
                LinearGradient(
                    colors: [.white.opacity(0.18), .white.opacity(0.08), .white.opacity(0.14)],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 0.85
            )
        }
    }

    @ViewBuilder
    private func shellRim(using shape: NotchShape) -> some View {
        if viewModel.isDragTargeted {
            shape.stroke(
                LinearGradient(
                    colors: [.cyan.opacity(0.95), .blue.opacity(0.85)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 2.4
            )
        } else if viewModel.isExpanded {
            shape.stroke(
                LinearGradient(
                    colors: [.white.opacity(0.04), .white.opacity(0.16), .white.opacity(0.10)],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 1.0
            )
        }
    }
}
