import SwiftUI

/// Artwork has no input or capture path. The scanner, in particular, is just vector ink.
/// Only the illustration animates: no full-window redraw loop for the instrument panel.
@MainActor
struct HyperSkinArtwork: View {
    let theme: AppTheme
    let active: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = false

    var body: some View {
        let plate = SkinPlate(theme)
        let animate = active && visible && !reduceMotion &&
            plate.animated && !ProcessInfo.processInfo.isLowPowerModeEnabled
        Group {
            if animate {
                TimelineView(.animation(minimumInterval: 1.0 / 12.0)) { tick in
                    frameAt(tick.date.timeIntervalSinceReferenceDate, reduceMotion: false)
                }
            } else {
                frameAt(0, reduceMotion: true)
            }
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { visible = true }
        .onDisappear { visible = false }
    }

    static func renderPhase(_ time: TimeInterval, reduceMotion: Bool) -> CGFloat {
        guard !reduceMotion else { return 0.25 }
        return CGFloat(time.truncatingRemainder(dividingBy: 12) / 12) * 2 * .pi
    }

    func frameAt(_ time: TimeInterval, reduceMotion: Bool) -> some View {
        let plate = SkinPlate(theme)
        let phase = Self.renderPhase(time, reduceMotion: reduceMotion)
        return SkinSurface { ctx, size in
            guard size.width > 0, size.height > 0 else { return }
            ctx.translateBy(x: size.width / 2, y: size.height / 2)
            let scale = min(size.width / 160, size.height / 124)
            ctx.scaleBy(x: scale, y: scale)
            SkinInk(ctx: ctx, reach: size.width / (2 * scale), phase: phase).printPlate(plate)
        }
    }
}

enum SkinPlate {
    case redline, blueprint, acid, matrix, orbital, mono

    @MainActor init(_ theme: AppTheme) {
        switch theme {
        case .redline: self = .redline
        case .blueprint: self = .blueprint
        case .acid: self = .acid
        case .matrix: self = .matrix
        case .engineeringV2: self = .orbital
        case .classicV1: self = .mono
        }
    }

    var animated: Bool { self != .orbital && self != .mono }
}

/// All drawings share a 124-unit vertical artboard. Wider previews extend the
/// side ornaments, never squash the centrepiece. No text or invented counters.
@MainActor
struct SkinInk {
    let ctx: SkinPainter
    let reach: CGFloat
    let phase: CGFloat
    typealias XY = (CGFloat, CGFloat)

    func printPlate(_ plate: SkinPlate) {
        switch plate {
        case .redline: redline()
        case .blueprint: blueprint()
        case .acid: acid()
        case .matrix: matrix()
        case .orbital:
            let ice = Color(hex: "81E7FE")
            halo(ice.opacity(0.28), 58)
            for i in 0..<3 {
                var layer = ctx
                layer.rotate(by: .degrees(Double(i * 60) + 25))
                layer.stroke(Path(ellipseIn: CGRect(x: -55, y: -18, width: 110, height: 36)),
                             with: .color(ice.opacity(0.75)), lineWidth: 2)
                layer.fill(Path(ellipseIn: CGRect(x: 51, y: -4, width: 8, height: 8)), with: .color(.white))
            }
            ring(0, 0, 12, ice.opacity(0.4), 1.4)
            dot(0, 0, 7, ice)
        case .mono:
            // A cut-paper landscape beneath a white sun.
            for i in 0..<12 {
                let t = CGFloat(i) / 11
                var contour = Path()
                for x in stride(from: -132, through: 132, by: 2) {
                    let u = CGFloat(x) / 132
                    let fade = 1 - u * u
                    let ridge = 18 * sin(5 * u - t * 2) + 9 * cos(u * 11 + t * 3)
                    let point = CGPoint(x: CGFloat(x), y: 46 * t + (ridge - 17) * fade)
                    if x == -132 { contour.move(to: point) } else { contour.addLine(to: point) }
                }
                ctx.stroke(contour, with: .color(.white.opacity(0.95 - 0.6 * Double(t))), lineWidth: 1.6)
            }
            dot(45, -31, 12, .white)
        }
    }

    func line(_ points: [XY], _ color: Color, _ width: CGFloat = 1) {
        guard let first = points.first else { return }
        var p = Path()
        p.move(to: CGPoint(x: first.0, y: first.1))
        for (x, y) in points.dropFirst() { p.addLine(to: CGPoint(x: x, y: y)) }
        ctx.stroke(p, with: .color(color), lineWidth: width)
    }

    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color) {
        ctx.fill(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(color))
    }

    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color, _ weight: CGFloat = 1) {
        ctx.stroke(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(color), lineWidth: weight)
    }

    func dot(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ color: Color) {
        ctx.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)),
                 with: .color(color))
    }

    func ring(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color, _ weight: CGFloat = 1) {
        ctx.stroke(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)),
                   with: .color(color), lineWidth: weight)
    }

    func cross(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) {
        rect(x - r, y - 0.5, 2 * r, 1, color)
        rect(x - 0.5, y - r, 1, 2 * r, color)
    }

    func halo(_ tint: Color, _ radius: CGFloat) {
        let square = CGRect(x: -radius, y: -radius, width: 2 * radius, height: 2 * radius)
        ctx.fill(Path(square), with: .radialGradient(Gradient(colors: [tint, tint.opacity(0)]),
                                                    center: .zero, startRadius: 0, endRadius: radius))
    }
}
