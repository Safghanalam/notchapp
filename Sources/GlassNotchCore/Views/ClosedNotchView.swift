import SwiftUI

public struct ClosedNotchView: View {
    let viewModel: NotchViewModel

    public init(viewModel: NotchViewModel) {
        self.viewModel = viewModel
    }

    private var hasMedia: Bool { viewModel.media.currentItem != nil }
    private var isPlaying: Bool { viewModel.media.currentItem?.isPlaying == true }
    private var upcomingEvent: CalendarEventItem? { viewModel.calendar.nextUpcomingEvent }
    private var isEventSoon: Bool {
        guard let event = upcomingEvent else { return false }
        return event.isHappeningNow() || event.isStartingSoon(within: 30)
    }

    public var body: some View {
        HStack(spacing: 0) {
            // Left wing
            HStack(spacing: 6) {
                if let item = viewModel.media.currentItem {
                    artworkBadge(for: item)
                        .transition(.scale(scale: 0.7).combined(with: .opacity))
                } else if isEventSoon, let event = upcomingEvent {
                    Circle()
                        .fill(event.color)
                        .frame(width: 8, height: 8)
                        .shadow(color: event.color.opacity(0.8), radius: 4)
                        .transition(.scale.combined(with: .opacity))
                } else if !viewModel.geometry.hasPhysicalNotch {
                    Image(systemName: "sparkles")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.78))
                }
            }
            .frame(width: NotchGeometry.wingWidth, alignment: .center)

            // Center spacer spanning the hardware notch (or pill title on non-notch displays)
            Group {
                if viewModel.geometry.hasPhysicalNotch {
                    Color.clear
                } else if let item = viewModel.media.currentItem {
                    Text(item.title)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.9))
                        .lineLimit(1)
                        .truncationMode(.tail)
                } else if let event = upcomingEvent, isEventSoon {
                    Text(event.title)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.9))
                        .lineLimit(1)
                } else {
                    Text("GlassNotch")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.65))
                }
            }
            .frame(width: viewModel.geometry.notchWidth)

            // Right wing
            HStack(spacing: 6) {
                if hasMedia {
                    AudioBarsView(isPlaying: isPlaying, tint: .white)
                        .transition(.scale(scale: 0.7).combined(with: .opacity))
                } else if viewModel.fileShelf.itemCount > 0 {
                    Text("\(viewModel.fileShelf.itemCount)")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(.white.opacity(0.92)))
                        .contentTransition(.numericText())
                        .transition(.scale.combined(with: .opacity))
                } else if isEventSoon {
                    Image(systemName: "calendar")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                }
            }
            .frame(width: NotchGeometry.wingWidth, alignment: .center)
        }
        .frame(width: viewModel.geometry.closedWidth, height: viewModel.geometry.closedHeight)
        .animation(.spring(response: 0.35, dampingFraction: 0.76), value: viewModel.media.currentItem?.title)
        .animation(.spring(response: 0.32, dampingFraction: 0.74), value: viewModel.fileShelf.itemCount)
        .contentShape(Rectangle())
        .onTapGesture {
            viewModel.expand()
        }
    }

    @ViewBuilder
    private func artworkBadge(for item: MediaItem) -> some View {
        if let image = viewModel.media.artworkImage {
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: item.isYouTube ? 24 : 18, height: 18)
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .strokeBorder(.white.opacity(0.18), lineWidth: 0.5)
                }
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [.blue.opacity(0.75), .purple.opacity(0.75)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: item.source.symbolName)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 18, height: 18)
        }
    }
}
