import SwiftUI

public struct MediaView: View {
    let media: MediaController
    let isRevealed: Bool

    public init(media: MediaController, isRevealed: Bool = true) {
        self.media = media
        self.isRevealed = isRevealed
    }

    public var body: some View {
        Group {
            if let item = media.currentItem {
                activePlayer(for: item)
            } else {
                emptyState
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            GeometryReader { geo in
                if let item = media.currentItem, let image = media.artworkImage {
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .blur(radius: 36)
                        .opacity(0.28)
                        .saturation(1.3)
                        .clipped()
                        .allowsHitTesting(false)
                        .animation(.easeInOut(duration: 0.45), value: item.title)
                }
            }
        }
        .clipped()
    }

    private func activePlayer(for item: MediaItem) -> some View {
        VStack(spacing: 10) {
            // Top row: Artwork + source badge + title/subtitle + equalizer
            HStack(spacing: 13) {
                Button {
                    media.openSourceApp()
                } label: {
                    artworkTile(for: item)
                }
                .buttonStyle(GlassSpringButtonStyle(pressedScale: 0.94))
                .help("Open \(item.sourceBadgeTitle)")
                .notchReveal(isRevealed, delay: 0.05, offsetY: -4, scale: 0.92)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        HStack(spacing: 4) {
                            Image(systemName: item.source.symbolName)
                                .font(.system(size: 8.5, weight: .semibold))
                            Text(item.sourceBadgeTitle)
                                .font(.system(size: 9.5, weight: .semibold))
                        }
                        .foregroundStyle(.white.opacity(0.92))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(.white.opacity(0.12)))

                        Spacer(minLength: 4)

                        AudioBarsView(isPlaying: item.isPlaying, tint: .white)
                    }

                    Text(item.title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .contentTransition(.interpolate)

                    Text(item.subtitle)
                        .font(.system(size: 11, weight: .regular))
                        .foregroundStyle(.white.opacity(0.65))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .notchReveal(isRevealed, delay: 0.08, offsetY: -3, scale: 0.95)
            }

            // Middle row: Full-width iPhone-style timeline scrubber (or JS-disabled tip pill for browsers)
            if item.duration > 0 {
                iPhoneTimelineBar(item: item, media: media)
                    .notchReveal(isRevealed, delay: 0.10, offsetY: -2, scale: 0.97)
            } else if item.source.isBrowser && media.jsDisabledSources.contains(item.source) {
                jsDisabledTipPill(for: item.source)
                    .notchReveal(isRevealed, delay: 0.10, offsetY: -2, scale: 0.97)
            }

            // Bottom row: Centered iPhone-style Prev / Play-Pause / Next controls
            HStack(spacing: 26) {
                transportButton(symbol: "backward.fill", size: 30, iconSize: 13) {
                    media.previousTrack()
                }
                .help("Previous (or restart)")

                transportButton(
                    symbol: item.isPlaying ? "pause.fill" : "play.fill",
                    size: 36,
                    iconSize: 15,
                    prominent: true
                ) {
                    media.togglePlayPause()
                }
                .help(item.isPlaying ? "Pause" : "Play")

                transportButton(symbol: "forward.fill", size: 30, iconSize: 13) {
                    media.nextTrack()
                }
                .help("Next")
            }
            .notchReveal(isRevealed, delay: 0.12, offsetY: 4, scale: 0.90)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.spring(response: 0.34, dampingFraction: 0.82), value: item.title)
    }

    private func jsDisabledTipPill(for source: MediaSource) -> some View {
        let menuPath = source == .safari
            ? "Develop → Allow JavaScript from Apple Events"
            : "View → Developer → Allow JavaScript from Apple Events"
        return HStack(spacing: 5) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(.white.opacity(0.62))
            Text("\(source.shortName): \(menuPath)")
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.68))
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 3.5)
        .background(Capsule(style: .continuous).fill(.white.opacity(0.08)))
        .overlay(Capsule(style: .continuous).strokeBorder(.white.opacity(0.12), lineWidth: 0.5))
        .help("Enable \(menuPath) in \(source.shortName) for live playback state, scrubbing, and controls.")
    }

    @ViewBuilder
    private func artworkTile(for item: MediaItem) -> some View {
        let width: CGFloat = item.isYouTube ? 88 : 54
        let height: CGFloat = item.isYouTube ? 50 : 54
        let radius: CGFloat = 10

        ZStack {
            if let image = media.artworkImage {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: width, height: height)
                    .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                    .shadow(color: .black.opacity(0.42), radius: 8, y: 3)
            } else {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.24, green: 0.34, blue: 0.62), Color(red: 0.42, green: 0.24, blue: 0.58)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: width, height: height)
                    .overlay {
                        Image(systemName: item.source.symbolName)
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(.white.opacity(0.92))
                    }
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(.white.opacity(0.18), lineWidth: 0.65)
        }
    }

    private func transportButton(
        symbol: String,
        size: CGFloat,
        iconSize: CGFloat,
        prominent: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: iconSize, weight: .semibold))
                .contentTransition(.symbolEffect(.replace))
                .foregroundStyle(prominent ? .black : .white.opacity(0.92))
                .frame(width: size, height: size)
                .background {
                    Circle().fill(prominent ? .white.opacity(0.96) : .white.opacity(0.12))
                }
                .glassEffect(
                    prominent ? .regular.tint(.white.opacity(0.20)).interactive() : .regular.interactive(),
                    in: Circle()
                )
        }
        .buttonStyle(GlassSpringButtonStyle(pressedScale: 0.85))
    }

    private var emptyState: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(.white.opacity(0.08))
                    .frame(width: 44, height: 44)
                Image(systemName: "waveform")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Nothing playing right now")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.90))
                Text("Play Music, Spotify, Apple TV, or YouTube in Safari, Brave, or Chrome.")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(1)
            }

            Spacer()

            Button {
                media.togglePlayPause()
            } label: {
                Image(systemName: "play.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(.white.opacity(0.12)))
                    .glassEffect(.regular.interactive(), in: Circle())
            }
            .buttonStyle(GlassSpringButtonStyle())
            .help("Send Play/Pause")
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Sleek iPhone Lock Screen / Dynamic Island style interactive timeline scrubber.
private struct iPhoneTimelineBar: View {
    let item: MediaItem
    let media: MediaController

    private var displayElapsed: TimeInterval {
        let raw = media.isScrubbing ? media.scrubValue : item.elapsed
        return min(max(0, raw), max(item.duration, 0.001))
    }

    private var progress: CGFloat {
        guard item.duration > 0 else { return 0 }
        return CGFloat(min(max(displayElapsed / item.duration, 0), 1))
    }

    private var remaining: TimeInterval {
        max(0, item.duration - displayElapsed)
    }

    private var trackHeight: CGFloat {
        media.isScrubbing ? 7.5 : 5.0
    }

    var body: some View {
        HStack(spacing: 9) {
            Text(Self.formatTime(displayElapsed))
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(media.isScrubbing ? 0.92 : 0.62))
                .monospacedDigit()
                .frame(width: 34, alignment: .leading)

            GeometryReader { geo in
                let w = max(geo.size.width, 1)
                let fillW = max(trackHeight, w * progress)
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(.white.opacity(0.20))
                        .frame(height: trackHeight)

                    Capsule(style: .continuous)
                        .fill(.white.opacity(media.isScrubbing ? 1.0 : 0.90))
                        .frame(width: progress > 0 ? min(fillW, w) : 0, height: trackHeight)
                        .shadow(color: .white.opacity(media.isScrubbing ? 0.35 : 0), radius: 5)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            guard item.canSeek, item.duration > 0 else { return }
                            let fraction = min(max(value.location.x / w, 0), 1)
                            media.isScrubbing = true
                            media.scrubValue = Double(fraction) * item.duration
                        }
                        .onEnded { value in
                            guard item.canSeek, item.duration > 0 else { return }
                            let fraction = min(max(value.location.x / w, 0), 1)
                            let target = Double(fraction) * item.duration
                            media.isScrubbing = false
                            media.seek(to: target)
                        }
                )
            }
            .frame(height: 16)
            .animation(.spring(response: 0.22, dampingFraction: 0.72), value: media.isScrubbing)

            Text("-\(Self.formatTime(remaining))")
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(media.isScrubbing ? 0.92 : 0.62))
                .monospacedDigit()
                .frame(width: 40, alignment: .trailing)
        }
    }

    private static func formatTime(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%d:%02d", m, s)
    }
}
