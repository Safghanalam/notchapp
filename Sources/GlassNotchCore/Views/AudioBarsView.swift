import SwiftUI

public struct AudioBarsView: View {
    public let isPlaying: Bool
    public var tint: Color = .white

    public init(isPlaying: Bool, tint: Color = .white) {
        self.isPlaying = isPlaying
        self.tint = tint
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !isPlaying)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            HStack(alignment: .center, spacing: 2.5) {
                ForEach(0..<3, id: \.self) { idx in
                    let height = barHeight(for: idx, time: t)
                    Capsule()
                        .fill(tint.opacity(isPlaying ? 0.92 : 0.42))
                        .frame(width: 2.5, height: height)
                        .animation(.easeOut(duration: 0.18), value: isPlaying)
                }
            }
            .frame(height: 14)
        }
    }

    private func barHeight(for index: Int, time: TimeInterval) -> CGFloat {
        guard isPlaying else { return 3.5 }
        let phase = Double(index) * 1.45
        let speed = 5.2 + Double(index) * 0.9
        let wave = (sin(time * speed + phase) + 1) * 0.5
        return 4 + CGFloat(wave) * 9.5
    }
}
