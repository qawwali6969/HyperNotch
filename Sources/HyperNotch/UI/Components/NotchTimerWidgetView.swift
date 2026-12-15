import SwiftUI

@MainActor
struct OrbitProgress: View {
    @ObservedObject var timer: NotchTimerManager
    let color: Color

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.2), lineWidth: 2)
            Circle()
                .trim(from: 0, to: CGFloat(max(0, min(1, timer.progress))))
                .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if timer.isPaused {
                Image(systemName: "pause.fill").font(.system(size: 6))
                    .foregroundStyle(color)
            }
        }
        .frame(width: 14, height: 14)
        .accessibilityHidden(true)
    }
}

@MainActor
struct CompactTimerHUDView: View {
    @ObservedObject private var localization = LocalizationManager.shared
    @ObservedObject private var timer = NotchTimerManager.shared
    @ObservedObject private var theme = ThemeManager.shared

    var body: some View {
        HStack(spacing: 5) {
            if timer.isRunning {
                let activeColor = theme.currentTheme == .engineeringV2 ? V2Colors.lime : Color.white
                let accent = timer.isPaused ? V2Colors.amber : activeColor
                OrbitProgress(timer: timer, color: accent)
                Text(timer.timeString)
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(accent)
                    .accessibilityLabel(timer.isPaused ? loc("Paused", "Пауза") : timer.timerLabel)
                    .accessibilityValue(timer.timeString)
                OrbitalIconButton(symbol: timer.isPaused ? "play.fill" : "pause.fill",
                                  title: timer.isPaused ? loc("Resume focus", "Продолжить") : loc("Pause focus", "Пауза"),
                                  size: 24) {
                    if timer.isPaused { timer.resume() } else { timer.pause() }
                }
                .accessibilityIdentifier("hud.timer.pause")
                OrbitalIconButton(symbol: "xmark", title: loc("Stop timer", "Остановить таймер"), size: 24) {
                    timer.stop()
                }
                .accessibilityIdentifier("hud.timer.stop")
            } else {
                Menu {
                    preset(5, loc("Break", "Перерыв"))
                    preset(15, loc("Sprint", "Спринт"))
                    preset(25, loc("Focus", "Фокус"))
                    preset(45, loc("Deep work", "Работа"))
                    preset(60, loc("Deep work", "Работа"))
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "timer")
                            .foregroundStyle(theme.currentTheme == .engineeringV2 ? V2Colors.lime : .white)
                        Text(loc("Focus", "Фокус"))
                        Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
                    }
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(V2Colors.dim)
                    .padding(.horizontal, 8)
                    .frame(height: 24)
                    .background(Color.white.opacity(0.075), in: .capsule)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .accessibilityIdentifier("hud.timer")
                .help(loc("Choose a focus or break timer", "Выбрать время работы или перерыва"))
            }
        }
        .fixedSize()
    }

    private func preset(_ minutes: Int, _ label: String) -> some View {
        Button("\(label) · \(minutes) \(loc("min", "мин"))") { timer.start(minutes: minutes, label: label) }
    }
}
