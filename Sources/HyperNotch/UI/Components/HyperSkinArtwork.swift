import SwiftUI

enum HyperSkinVariant { case panel, preview, compact }

/// Artwork has no input or capture path. The scanner, in particular, is just vector ink.
/// Only the illustration animates: no full-window redraw loop for the instrument panel.
@MainActor
struct HyperSkinArtwork: View {
    let theme: AppTheme
    let variant: HyperSkinVariant
    let active: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var visible = false

    var body: some View {
        let plate = SkinPlate(theme)
        let animate = active && visible && !reduceMotion && variant != .panel &&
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
        .opacity(variant == .panel && contrast == .increased ? 0.32 : 1)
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
        let mode = variant
        return SkinSurface { ctx, size in
            guard size.width > 0, size.height > 0 else { return }
            ctx.translateBy(x: size.width / 2, y: size.height / 2)
            if mode == .panel {
                SkinInk(ctx: ctx, reach: size.width / 2, phase: 0).bezel(plate, halfHeight: size.height / 2)
            } else {
                let small = mode == .compact
                let scale = min(size.width / (small ? 144 : 160), size.height / (small ? 108 : 124))
                ctx.scaleBy(x: scale, y: scale)
                let ink = SkinInk(ctx: ctx, reach: size.width / (2 * scale), phase: phase)
                ink.printPlate(plate, compact: small)
            }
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

    func printPlate(_ plate: SkinPlate, compact: Bool) {
        switch plate {
        case .redline: redline(compact)
        case .blueprint: blueprint(compact)
        case .acid: acid(compact)
        case .matrix: matrix(compact)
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

    // Peripheral patterns keep the central text and input surfaces free of interference.
    func bezel(_ plate: SkinPlate, halfHeight h: CGFloat) {
        let w = reach
        guard h > 16, w > 40 else { return }
        switch plate {
        case .redline:
            let carmine = Color(hex: "F32948")
            for s: CGFloat in [-1, 1] {
                for i in 0..<19 {
                    let y = h - 24 - CGFloat(i) * 6
                    rect(s * (w - 8), y, i % 4 == 0 ? 4 : 2, 3, carmine.opacity(i % 4 == 0 ? 0.58 : 0.22))
                }
                for i in 0..<3 {
                    let x = s * (w - 6 - CGFloat(i) * 4)
                    let y = -h + 26 + CGFloat(i) * 13
                    line([(x, -h), (x, y), (x - s * 26, y), (x - s * 26, y + 7),
                          (x - s * 82, y + 7)], carmine.opacity(0.24), 1.5)
                }
            }
            for i in -12...12 {
                rect(CGFloat(i) * 6, h - 6, i % 5 == 0 ? 4 : 2, 3, carmine.opacity(0.45))
            }
        case .blueprint:
            let azure = Color(hex: "8DCCFF")
            for x in stride(from: -w, through: w, by: 24) {
                rect(x, -h, 0.5, 2 * h, azure.opacity(0.065))
            }
            for y in stride(from: -h, through: h, by: 24) {
                rect(-w, y, 2 * w, 0.5, azure.opacity(0.065))
            }
            for s: CGFloat in [-1, 1] {
                let x = s * (w - 7)
                for y in stride(from: -h + 12, to: h - 10, by: 48) {
                    cross(x, y, 3, azure.opacity(0.57))
                    rect(x - 0.5, y + 4, 1, 38, azure.opacity(0.16))
                }
            }
        case .acid:
            let lime = Color(hex: "DEFF19")
            for s: CGFloat in [-1, 1] {
                for i in 0..<14 {
                    let x = s * (w - 26 - CGFloat(i) * 7)
                    line([(x, h - 6), (x + 3, h - 1)], lime.opacity(0.62), 3.2)
                }
                for i in 0...5 {
                    cross(s * (w - 7), -h + 14 + CGFloat(i) * 54, 3, lime.opacity(0.58))
                }
            }
        case .matrix:
            let amber = Color(hex: "F8571D")
            var perforations = Path()
            for s: CGFloat in [-1, 1] {
                for i in 0..<2 {
                    let x = s * (w - 6 - CGFloat(i) * 4)
                    for y in stride(from: -h + 6, to: h - 12, by: 5) {
                        perforations.addEllipse(in: CGRect(x: x - 0.8, y: y, width: 1.6, height: 1.6))
                    }
                }
                dot(s * (w - 9), h - 12, 1.5, amber)
            }
            ctx.fill(perforations, with: .color(.white.opacity(0.16)))
        case .mono, .orbital: break
        }
    }
}
