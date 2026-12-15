import SwiftUI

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
        return SkinSurface { context, size in
            let step = size.width / 59
            var title = Path()
            for (letter, rows) in glyphs.enumerated() {
                for (row, bits) in rows.enumerated() {
                    for col in 0..<5 where bits & (1 << (4 - col)) != 0 {
                        let box = CGRect(x: CGFloat(letter * 6 + col) * step, y: CGFloat(row) * step,
                                         width: step, height: step)
                        let mark = round ? Path(ellipseIn: box.insetBy(dx: 0.12, dy: 0.12)) : Path(box)
                        title.addPath(mark)
                    }
                }
            }
            context.fill(title, with: .color(palette.text))
        }
        .frame(width: 94.4, height: 11.2)
        .accessibilityLabel("HyperNotch")
    }
}

/// A single pictogram in the empty state. The nodes are sampled along
/// the actual contours, never scaled up from a raster. A lit drop arrow
/// only moves when the system reports that a file is above the shelf.
@MainActor
struct SkinHint: View {
    enum Mark { case inbox, camera, connect }
    let theme: AppTheme
    let mark: Mark
    var targeted = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let ink = theme.palette
        let shape = mark
        let skin = theme
        let strong = contrast == .increased
        return ZStack {
            SkinSurface { ctx, size in
                ctx.translateBy(x: size.width / 2, y: size.height / 2)
                let glyph = SkinHintInk(painter: ctx, theme: skin)
                glyph.body(shape, tint: ink.text.opacity(strong ? 1 : 0.84))
            }
            SkinSurface { ctx, size in
                ctx.translateBy(x: size.width / 2, y: size.height / 2)
                let glyph = SkinHintInk(painter: ctx, theme: skin)
                glyph.signal(shape, tint: ink.signal)
            }
            .offset(y: targeted && !reduceMotion ? 7 : 0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: targeted)
        }
        .frame(width: 124, height: 104)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

@MainActor
private struct SkinHintInk {
    typealias Point = (CGFloat, CGFloat)
    let painter: SkinPainter
    let theme: AppTheme

    // The four stocks share a drawing but not a texture: discrete pixels,
    // engraved lines, bold strokes or small circular LEDs.
    func trace(_ points: [Point], _ color: Color, weight: CGFloat = 1) {
        guard let first = points.first else { return }
        var path = Path()
        path.move(to: CGPoint(x: first.0, y: first.1))
        var last = first
        for p in points.dropFirst() {
            let dx = p.0 - last.0, dy = p.1 - last.1
            if theme == .blueprint || theme == .acid {
                path.addLine(to: CGPoint(x: p.0, y: p.1))
            } else {
                let step: CGFloat = theme == .matrix ? 3.5 : 4
                let count = max(1, Int((hypot(dx, dy) / step).rounded()))
                let diameter: CGFloat = (theme == .matrix ? 1.85 : 2.6) * weight
                for i in 0..<count {
                    let fraction = CGFloat(i) / CGFloat(count)
                    let x = last.0 + dx * fraction, y = last.1 + dy * fraction
                    let box = CGRect(x: x - diameter / 2, y: y - diameter / 2, width: diameter, height: diameter)
                    if theme == .matrix { path.addEllipse(in: box) }
                    else { path.addRect(box) }
                }
            }
            last = p
        }
        if theme == .blueprint || theme == .acid {
            painter.stroke(path, with: .color(color), lineWidth: (theme == .acid ? 2.4 : 1.2) * weight)
        } else {
            painter.fill(path, with: .color(color))
        }
    }

    func body(_ mark: SkinHint.Mark, tint: Color) {
        switch mark {
        case .inbox:
            // A sloping tray with a recess, not a gauge or sample data.
            trace([(-10,-8),(-29,-8),(-43,15),(-43,33),(43,33),(43,15),(29,-8),(10,-8)], tint)
            trace([(-43,15),(-17,15),(-12,22),(12,22),(17,15),(43,15)], tint)
        case .camera:
            for x: CGFloat in [-1, 1] {
                for y: CGFloat in [-1, 1] {
                    trace([(23*x,29*y),(42*x,29*y),(42*x,12*y)], tint)
                }
            }
            let arc: [Point] = (0...32).map { i in
                let a = CGFloat(i) * .pi / 16
                return (17 * cos(a), 17 * sin(a))
            }
            trace(arc, tint)
        case .connect:
            trace([(-42,0),(-42,-24),(42,-24),(42,24),(-42,24),(-42,0)], tint)
            trace([(-34,-13),(34,-13)], tint.opacity(0.5))
        }
    }

    func signal(_ mark: SkinHint.Mark, tint: Color) {
        switch mark {
        case .inbox:
            trace([(0,-36),(0,4)], tint, weight: 1.28)
            trace([(-12,-8),(0,4),(12,-8)], tint, weight: 1.28)
        case .camera:
            painter.fill(Path(ellipseIn: CGRect(x: -3, y: -3, width: 6, height: 6)), with: .color(tint))
        case .connect:
            trace([(-11,6),(11,6)], tint, weight: 1.3)
            trace([(0,-5),(0,17)], tint, weight: 1.3)
        }
    }
}
