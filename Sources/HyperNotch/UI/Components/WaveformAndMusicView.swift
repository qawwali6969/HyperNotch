import SwiftUI

struct LiveWaveformView: View {
    let isPlaying: Bool
    var barColor: Color = .green
    var maxHeight: CGFloat = 14
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if reduceMotion || !isPlaying {
                bars(at: 1)
            } else {
                TimelineView(.periodic(from: .now, by: 0.2)) { timeline in
                    bars(at: timeline.date.timeIntervalSinceReferenceDate)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func bars(at time: Double) -> some View {
        HStack(spacing: 2) {
            ForEach(0..<5, id: \.self) { index in
                let offset = Double(index) * 1.8
                let level = isPlaying ? sin(time * (7.5 + Double(index % 3) * 2) + offset) * 0.4 + 0.6 : 0.25
                Capsule().fill(barColor)
                    .frame(width: 2, height: max(3, maxHeight * CGFloat(level)))
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: level)
            }
        }
        .frame(height: maxHeight)
    }
}

@MainActor
struct CompactMusicHUDView: View {
    @ObservedObject private var media = MediaManager.shared
    @ObservedObject private var theme = ThemeManager.shared

    var body: some View {
        HStack(spacing: 4) {
            LiveWaveformView(isPlaying: media.isPlaying,
                             barColor: theme.currentTheme == .engineeringV2 ? V2Colors.ice1 : .white)
            Text(media.trackTitle.isEmpty ? (media.activeApp?.rawValue ?? loc("Music", "Музыка")) : media.trackTitle)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(V2Colors.milk)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .help([media.trackTitle, media.artist].filter { !$0.isEmpty }.joined(separator: " · "))
                .accessibilityValue(media.artist)
            OrbitalIconButton(symbol: "backward.fill", title: loc("Previous track", "Предыдущий трек"), size: 24) {
                media.previousTrack()
            }
            OrbitalIconButton(symbol: media.isPlaying ? "pause.fill" : "play.fill",
                              title: media.isPlaying ? loc("Pause music", "Пауза") : loc("Play music", "Воспроизвести"),
                              selected: media.isPlaying, size: 24) {
                media.togglePlayPause()
            }
            OrbitalIconButton(symbol: "forward.fill", title: loc("Next track", "Следующий трек"), size: 24) {
                media.nextTrack()
            }
        }
    }
}
