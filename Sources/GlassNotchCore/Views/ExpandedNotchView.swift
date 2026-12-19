import SwiftUI

public struct ExpandedNotchView: View {
    let viewModel: NotchViewModel
    @Namespace private var tabNamespace

    public init(viewModel: NotchViewModel) {
        self.viewModel = viewModel
    }

    private var horizontalInset: CGFloat {
        // Strictly inside NotchShape concave ear wall (14pt) + clean 12pt inner margin = 26pt.
        viewModel.geometry.hasPhysicalNotch ? NotchGeometry.topEarRadius + 12 : 14
    }

    private var revealed: Bool { viewModel.isContentRevealed }

    private var contentCardHeight: CGFloat {
        viewModel.selectedTab == .media ? 144 : 176
    }

    public var body: some View {
        VStack(spacing: 8) {
            if viewModel.geometry.hasPhysicalNotch {
                Color.clear
                    .frame(height: max(viewModel.geometry.notchHeight, 26))
            }

            headerBar
                .padding(.horizontal, horizontalInset)
                .notchReveal(revealed, delay: 0.025, offsetY: -10, scale: 0.88)

            // Concentric rounded Liquid Glass card (outer 28pt - bottom/side 12pt = 16pt)
            ZStack {
                switch viewModel.selectedTab {
                case .media:
                    MediaView(media: viewModel.media, isRevealed: revealed)
                        .id(NotchTab.media)
                        .transition(tabTransition)
                case .calendar:
                    CalendarView(calendarManager: viewModel.calendar)
                        .id(NotchTab.calendar)
                        .transition(tabTransition)
                case .files:
                    FileBoxView(fileShelf: viewModel.fileShelf, isDragTargeted: viewModel.isDragTargeted)
                        .id(NotchTab.files)
                        .transition(tabTransition)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: contentCardHeight)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.white.opacity(0.055))
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.16), .white.opacity(0.05)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.7
                    )
            }
            .padding(.horizontal, horizontalInset)
            .padding(.bottom, 12)
            .notchReveal(revealed, delay: 0.065, offsetY: -16, scale: 0.86)
        }
        .padding(.top, viewModel.geometry.hasPhysicalNotch ? 0 : 12)
        .frame(
            width: viewModel.geometry.expandedWidth,
            height: viewModel.geometry.expandedHeight(for: viewModel.selectedTab),
            alignment: .top
        )
    }

    private var tabTransition: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .scale(scale: 0.96)).combined(with: .offset(y: 4)),
            removal: .opacity.combined(with: .scale(scale: 0.98))
        )
    }

    private var headerBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 2) {
                ForEach(NotchTab.allCases) { tab in
                    tabButton(for: tab)
                }
            }
            .padding(2.5)
            .background(Capsule().fill(.white.opacity(0.07)))
            .glassEffect(.regular.tint(.black.opacity(0.18)), in: Capsule())

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.65)) {
                        viewModel.togglePin()
                    }
                } label: {
                    Image(systemName: viewModel.isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(viewModel.isPinned ? Color.cyan : .white.opacity(0.84))
                        .rotationEffect(.degrees(viewModel.isPinned ? 0 : 30))
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(viewModel.isPinned ? Color.cyan.opacity(0.20) : .white.opacity(0.08)))
                        .glassEffect(.regular.interactive(), in: Circle())
                }
                .buttonStyle(GlassSpringButtonStyle())
                .help(viewModel.isPinned ? "Unpin notch" : "Keep notch open")

                Button {
                    viewModel.openSettings()
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.84))
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(.white.opacity(0.08)))
                        .glassEffect(.regular.interactive(), in: Circle())
                }
                .buttonStyle(GlassSpringButtonStyle())
                .help("Settings")
            }
        }
        .frame(height: 30)
    }

    private func tabButton(for tab: NotchTab) -> some View {
        let isSelected = viewModel.selectedTab == tab
        return Button {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                viewModel.selectTab(tab)
            }
        } label: {
            HStack(spacing: 4.5) {
                Image(systemName: tab.symbolName)
                    .font(.system(size: 9.5, weight: .semibold))
                Text(tab.title)
                    .font(.system(size: 10.5, weight: .semibold))

                if tab == .files, viewModel.fileShelf.itemCount > 0 {
                    Text("\(viewModel.fileShelf.itemCount)")
                        .font(.system(size: 8.5, weight: .bold, design: .rounded))
                        .foregroundStyle(isSelected ? .black : .white)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(isSelected ? .white : .white.opacity(0.24)))
                        .contentTransition(.numericText())
                }
            }
            .foregroundStyle(isSelected ? .white : .white.opacity(0.66))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background {
                if isSelected {
                    Capsule()
                        .fill(.white.opacity(0.18))
                        .matchedGeometryEffect(id: "active-tab-pill", in: tabNamespace)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(GlassSpringButtonStyle(pressedScale: 0.92))
    }
}
