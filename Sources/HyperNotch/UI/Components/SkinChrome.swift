import SwiftUI

/// Static registration marks: keep animation in HyperSkinArtwork alone.
@MainActor
struct SkinRegistration: View {
    let theme: AppTheme
    var isRail = false

    var body: some View {
        let palette = theme.palette
        let signal = palette.line
        let accent = palette.accent
        let rail = isRail
        return SkinSurface { context, size in
            let w = size.width, h = size.height
            guard w > 24, h > 16 else { return }
            @MainActor func block(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ ink: Color) {
                context.fill(Path(CGRect(x: x, y: y, width: width, height: height)), with: .color(ink))
            }
            @MainActor func dot(_ x: CGFloat, _ y: CGFloat, _ ink: Color) {
                context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.55, height: 1.55)), with: .color(ink))
            }
            switch theme {
            case .redline:
                let columns = rail ? 44 : 12
                for index in 0..<columns {
                    let x = CGFloat(index) * 3
                    let ink = index % 4 == 0 ? accent : signal
                    block(w - 6 - x, h - 4, 1.5, index % 4 == 0 ? 3 : 1.5, ink)
                    block(4 + x, 2, 1.5, index % 4 == 0 ? 3 : 1.5, ink)
                }
                block(0, 0, 2, 8, signal)
                block(w - 2, h - 8, 2, 8, signal)
                if rail { block(0, h - 1, w, 1, signal.opacity(0.8)) }
            case .blueprint:
                for x in [CGFloat(1), w - 1] {
                    for y in [CGFloat(1), h - 1] {
                        block(x - 1, y == 1 ? 0 : h - 8, 2, 8, accent)
                        block(x == 1 ? 0 : w - 8, y - 1, 8, 2, accent)
                    }
                }
                if rail {
                    for index in 0..<Int(w / 8) {
                        let height: CGFloat = index.isMultiple(of: 5) ? 4 : 2
                        block(CGFloat(index) * 8, h - height, 1, height, signal.opacity(0.8))
                    }
                }
            case .acid:
                let count = rail ? 12 : 5
                for index in 0..<count {
                    let x = w - 9 - CGFloat(index) * 6
                    var stripe = Path()
                    stripe.move(to: CGPoint(x: x, y: h - 1))
                    stripe.addLine(to: CGPoint(x: x + 3, y: h - 5))
                    context.stroke(stripe, with: .color(accent), lineWidth: 2.5)
                }
                block(0, 0, rail ? 60 : 12, 2, accent)
                if rail { block(0, h - 1, w - 85, 1, accent.opacity(0.42)) }
            case .matrix:
                if rail {
                    let n = Int(w / 3.5)
                    for index in 0..<n {
                        dot(CGFloat(index) * 3.5 + 1.5, h - 2.75, index % 16 == 0 ? signal : accent.opacity(0.42))
                    }
                } else {
                    for index in 0..<5 {
                        dot(w - 17 - CGFloat(index) * 5, h - 6, index == 0 ? signal : accent.opacity(0.35))
                    }
                }
            default: break
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A hand-set five-by-seven wordmark. The same glyphs become square pixels
/// on a cartridge, luminous CRT cells or individual LEDs on the dot theme.
@MainActor
struct SkinWordmark: View {
    let theme: AppTheme
    private static let glyphs: [[Int]] = [
        [17,17,17,31,17,17,17], [17,17,10,4,4,4,4], [30,17,17,30,16,16,16],
        [31,16,16,30,16,16,31], [30,17,17,30,20,18,17], [17,25,25,21,19,19,17],
        [14,17,17,17,17,17,14], [31,4,4,4,4,4,4], [15,16,16,16,16,16,15],
        [17,17,17,31,17,17,17]
    ]

    var body: some View {
        let glyphs = Self.glyphs
        let palette = theme.palette
        let round = theme == .matrix
        let glow = theme == .blueprint
        return SkinSurface { context, size in
            let step = size.width / 59
            var title = Path(), suffix = Path()
            for (letter, rows) in glyphs.enumerated() {
                for (row, bits) in rows.enumerated() {
                    for col in 0..<5 where bits & (1 << (4 - col)) != 0 {
                        let box = CGRect(x: CGFloat(letter * 6 + col) * step, y: CGFloat(row) * step,
                                         width: step, height: step)
                        let mark = round ? Path(ellipseIn: box.insetBy(dx: 0.12, dy: 0.12)) : Path(box)
                        if letter < 5 { title.addPath(mark) } else { suffix.addPath(mark) }
                    }
                }
            }
            context.fill(title, with: .color(palette.accent))
            context.fill(suffix, with: .color(glow ? palette.signal : palette.text))
        }
        .frame(width: 94.4, height: 11.2)
        .shadow(color: glow ? palette.signal.opacity(0.66) : .clear, radius: 3)
        .accessibilityLabel("HyperNotch")
    }
}

/// The same area is reserved in every skin; decorative views aren't targets.
@MainActor
struct SkinIllustration: View {
    @ObservedObject private var theme = ThemeManager.shared
    @ObservedObject private var coordinator = NotchStateCoordinator.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        let skin = theme.currentTheme
        return HyperSkinArtwork(theme: skin, variant: .preview,
                                active: !reduceMotion && coordinator.isExpanded && !coordinator.isPalettePresented)
            .frame(width: width, height: height)
            .background(skin.palette.background)
            .clipShape(RoundedRectangle(cornerRadius: skin.radius(12)))
            .overlay {
                RoundedRectangle(cornerRadius: skin.radius(12))
                    .strokeBorder(skin.palette.line.opacity(0.45))
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
