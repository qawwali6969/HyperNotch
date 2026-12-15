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
        return Canvas { ctx, size in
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

private enum SkinPlate {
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
private struct SkinInk {
    let ctx: GraphicsContext
    let reach: CGFloat
    let phase: CGFloat
    typealias XY = (CGFloat, CGFloat)

    func printPlate(_ plate: SkinPlate, compact: Bool) {
        switch plate {
        case .redline: redline(compact)
        case .blueprint: blueprint(compact)
        case .acid: acid(compact)
        case .matrix: matrix(compact)
        case .orbital, .mono:
            let ink: Color = plate == .mono ? .white : Color(hex: "81E7FE")
            for i in 0..<3 {
                var layer = ctx
                layer.rotate(by: .degrees(Double(i * 60) + 25))
                layer.stroke(Path(ellipseIn: CGRect(x: -55, y: -18, width: 110, height: 36)),
                             with: .color(ink.opacity(0.75)), lineWidth: 2)
            }
            dot(0, 0, 7, ink)
            dot(50, 23, 4, ink)
        }
    }

    private func line(_ points: [XY], _ color: Color, _ width: CGFloat = 1) {
        guard let first = points.first else { return }
        var p = Path()
        p.move(to: CGPoint(x: first.0, y: first.1))
        for (x, y) in points.dropFirst() { p.addLine(to: CGPoint(x: x, y: y)) }
        ctx.stroke(p, with: .color(color), lineWidth: width)
    }

    private func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color) {
        ctx.fill(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(color))
    }

    private func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color, _ weight: CGFloat = 1) {
        ctx.stroke(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(color), lineWidth: weight)
    }

    private func dot(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ color: Color) {
        ctx.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)),
                 with: .color(color))
    }

    private func ring(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color, _ weight: CGFloat = 1) {
        ctx.stroke(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)),
                   with: .color(color), lineWidth: weight)
    }

    private func cross(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) {
        rect(x - r, y - 0.5, 2 * r, 1, color)
        rect(x - 0.5, y - r, 1, 2 * r, color)
    }

    private func halo(_ tint: Color, _ radius: CGFloat) {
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

// MARK: - Redline / screen-printed arcade guardian
private extension SkinInk {
    // A half-mask in seven ink values, mirrored about the visor seam.
    static let maskRows = [
        "..................r",
        ".................rr",
        "................rwr",
        "...............rwrb",
        "..............rwrbb",
        ".............rwrbb.",
        "rrrrrrrr....rrrbbb.",
        "wworrrrrrr.rrrrbb..",
        "orrrbbbbrrrrrrbb...",
        "rrbbbbbb.rrrrbbb...",
        "rbbb.....brrbbbr...",
        "bb....bb..bbbrrr...",
        "bb...brrb...brro...",
        "rr..brrrrb..bbrr...",
        "rrrbbrrrrrbb.bbrb..",
        "rrrrrrrbbrrr.rbbr..",
        "bobrrrb..brrrorrb..",
        "bbbrrbb...brrrbrb..",
        "b..bb......brrbbb..",
        "b.........owbbrrb..",
        "r......owwwrrbror..",
        "rrb.owwwworbbbror..",
        "brroooorrbb..bror..",
        "bbrbbbbbb...rrbrb..",
        "bbrb.....bbrrrbb...",
        "rbrro...broorbbr...",
        "rbrro..bborrb.or...",
        "rbbbr.bbrorb.ro....",
        "rbrbbr.rorb.br.....",
        "bbrbbr.rrb.br......",
        "rbrbrb.bb.br.......",
        "rbrbrb...br........",
        "bbrbbb..br.........",
        "bbbbb.bbr..........",
        "rrrbbrrb...........",
        "oworrrb............",
        "rrrbb.............."
    ]

    static let maskInks = [Color(hex: "080208"), Color(hex: "6F0C24"),
                           Color(hex: "D51539"), Color(hex: "FF694D"), Color(hex: "FFDC99")]

    static let maskLayers: [Path] = {
        var layers = Array(repeating: Path(), count: maskInks.count)
        let indices: [Character: Int] = [".": 0, "b": 1, "r": 2, "o": 3, "w": 4]
        for (row, pixels) in maskRows.enumerated() {
            guard let last = pixels.lastIndex(where: { $0 != "." }) else { continue }
            for (col, pixel) in pixels[...last].enumerated() {
                let x = CGFloat(col) * 3
                let y = CGFloat(row) * 3 - 55
                let k = indices[pixel] ?? 0
                for left in [x, -x - 3] {
                    layers[k].addRect(CGRect(x: left, y: y, width: 3.05, height: 3.05))
                }
            }
        }
        return layers
    }()

    func redline(_ compact: Bool) {
        let scarlet = Self.maskInks[2], gold = Self.maskInks[4]
        let heat = (1 + cos(phase * 4)) / 2
        halo(scarlet.opacity(0.53), 82)
        for s: CGFloat in [-1, 1] {
            for n in 0..<5 {
                let k = CGFloat(n)
                let y = k * 7 - 18
                let elbow = s * (60 + k * 5)
                line([(s * 26, y), (elbow, y), (elbow, y + k * 5),
                      (s * reach, y + k * 5)], scarlet.opacity(0.47), 2)
                let x = elbow + s * (reach - abs(elbow)) * (0.5 + 0.5 * sin(phase * 2 + k))
                rect(x - 3, y + k * 5 - 1, 6, 2, n == 2 ? gold : scarlet)
            }
            if !compact {
                let edge = reach - 7
                box(s * edge - 4, -45, 8, 8, scarlet, 1.5)
                rect(s * edge - 2, -43, 4, 4, gold.opacity(0.84))
                for i in 0..<8 {
                    rect(s * (edge - CGFloat(i) * 4), 46, 2, i % 3 == 0 ? 8 : 5, scarlet)
                }
                for y in stride(from: -53, to: 47, by: 5) {
                    let x = s * (reach - 24)
                    rect(x, CGFloat(y), 2, 2, scarlet.opacity(0.62))
                }
            }
        }
        for (index, layer) in Self.maskLayers.enumerated() {
            ctx.fill(layer, with: .color(Self.maskInks[index]))
        }
        // The light runs down the visor in discrete horizontal pixels.
        for side: CGFloat in [-1, 1] {
            let index = (3 + 6 * heat).rounded()
            rect(side * ((index + 0.5) * 3) - 3, 14 - (index / 2).rounded() * 3, 6, 3, .white)
            rect(side * 19 - 1, -18, 2, 3, gold.opacity(0.3 + heat * 0.7))
        }
    }
}

// MARK: - Blueprint / iridology on a phosphor circuit board
private extension SkinInk {
    func blueprint(_ compact: Bool) {
        let frost = Color(hex: "CEF6FF"), blue = Color(hex: "669DFF")
        let signal = Color(hex: "94D8FF"), black = Color(hex: "041124")
        halo(blue.opacity(0.42), 89)
        for s: CGFloat in [-1, 1] {
            for n in 0..<9 {
                let i = CGFloat(n - 4), y = i * 6
                let x = s * (61 + abs(i) * 4)
                let end = s * (reach - 5 - (n % 2 == 0 ? 0 : 8))
                let out = y + i * 5
                let trace = [(s * 33, y), (x - s * 10, y), (x + s * 10, out), (end, out)]
                line(trace, signal.opacity(0.43), 1.25)
                ring(end, out, 1.6, blue, 1)
            }
            for q: CGFloat in [-1, 1] {
                line([(s * 61, q * 35), (s * 61, q * 47), (s * 49, q * 47)], signal, 1.6)
                cross(s * 44, q * 40, 2.5, frost)
                dot(s * 61, q * 47, 1.5, frost)
            }
        }

        // Interlaced iris engraved in an almond-shaped aperture.
        var eye = Path()
        eye.move(to: CGPoint(x: -59, y: 0))
        eye.addCurve(to: CGPoint(x: 59, y: 0), control1: CGPoint(x: -25, y: -43), control2: CGPoint(x: 28, y: -43))
        eye.addCurve(to: CGPoint(x: -59, y: 0), control1: CGPoint(x: 25, y: 40), control2: CGPoint(x: -25, y: 40))
        ctx.fill(eye, with: .color(black))
        ctx.stroke(eye, with: .color(blue.opacity(0.55)), lineWidth: 6)
        ctx.stroke(eye, with: .color(frost), lineWidth: 2.2)
        var cut = ctx
        cut.clip(to: eye)
        for y in stride(from: -30, through: 30, by: 3) {
            let stripe = CGRect(x: -60, y: CGFloat(y), width: 120, height: 1.35)
            cut.fill(Path(stripe), with: .color(signal.opacity(0.54)))
        }
        let x = 5 * sin(phase * 2), y = 1.4 * cos(phase * 3)
        dot(x, y, 27.4, black)
        for (r, a): (CGFloat, Double) in [(26, 0.94), (23, 0.53), (15, 0.77), (11.3, 1)] {
            ring(x, y, r, signal.opacity(a), 1.4)
        }
        var rays = Path()
        let count = compact ? 30 : 72
        for n in 0..<count {
            let a = CGFloat(n) * 2 * .pi / CGFloat(count) + phase
            let inner = 12 + CGFloat(n % 4)
            let outer = 24 - CGFloat((n * 11) % 7)
            rays.move(to: CGPoint(x: x + cos(a) * inner, y: y + sin(a) * inner))
            rays.addLine(to: CGPoint(x: x + cos(a) * outer, y: y + sin(a) * outer))
        }
        ctx.stroke(rays, with: .color(frost), lineWidth: compact ? 2.5 : 1.08)
        dot(x - 7, y - 7, 4.9, .white)
        dot(x + 5, y + 6, 1.9, frost)
        for i in -12...12 {
            rect(CGFloat(i) * 3, -52, 1.3, i % 4 == 0 ? 6 : 2, signal.opacity(0.8))
        }
        let scan = 27 * sin(phase * 3)
        rect(-63, scan - 2, 126, 4, signal.opacity(0.14))
        rect(-64, scan - 0.5, 128, 1, frost.opacity(0.87))
        rect(-67, scan - 2, 4, 4, .white)
        rect(63, scan - 2, 4, 4, .white)
        if !compact {
            for i in 0..<5 {
                rect(-13 + 6 * CGFloat(i), 46, 3, 3, i == 2 ? frost : blue)
            }
        }
    }
}

// MARK: - Acid / orthographically projected head in a survey grid
private extension SkinInk {
    // Horizontal slices (height, width, depth, relief at centre). Raised brow,
    // recessed eye sockets, nose and philtrum make a face rather than a sphere.
    static let contours: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
        (-52, 3, 4, 0), (-50, 13, 14, 0), (-46, 21, 23, 0), (-40, 27, 29, 0),
        (-32, 31, 33, 0), (-24, 33, 35, 0), (-16, 33, 36, 1), (-12, 32, 36, 3),
        (-8, 31, 34, 5), (-4, 31, 33, 7), (0, 31, 34, 9), (5, 30, 34, 12),
        (9, 29, 33, 14), (12, 28, 32, 9), (14, 27, 32, 4), (18, 26, 32, 4),
        (21, 25, 32, 6), (23, 24, 31, 4), (25, 23, 31, 6), (28, 22, 30, 3),
        (32, 20, 29, 4), (36, 16, 28, 5), (39, 11, 24, 6), (40, 5, 21, 5)
    ]

    func acid(_ compact: Bool) {
        let lime = Color(hex: "DAFF00"), stone = Color(hex: "F0F4E4")
        let dim = stone.opacity(0.26)
        let yaw = 0.91 + 0.20 * sin(phase * 2)
        let front = cos(yaw), side = sin(yaw)
        for n in -3...3 {
            let u = CGFloat(n) * 17
            line([(-reach, u), (reach, u)], stone.opacity(0.10))
        }
        for x in stride(from: -reach + 7, to: reach, by: 17) {
            line([(x, -54), (x, 53)], stone.opacity(0.10))
        }
        for s: CGFloat in [-1, 1] {
            cross(s * 55, -34, 4, lime)
            cross(s * 55, 34, 4, stone)
            for i in 0..<9 {
                let x = s * (reach - 6 - CGFloat(i) * 3)
                let height: CGFloat = i % 3 == 0 ? 23 : 14
                rect(x, 15 - height, 1.5, height, dim)
            }
        }
        // A cropped neck and shoulder silhouette persists behind the jaw.
        for n in -8...8 {
            let k = CGFloat(n) / 8
            line([(k * 15 - 5, 15), (k * 16 - 7, 42), (k * 50 - 7, 55)], dim, 1.1)
        }
        let cols = compact ? 12 : 24
        var previous: [XY] = []
        var lattice = Path()
        for (h, rx, rz, relief) in Self.contours {
            var row: [XY] = []
            for col in 0...cols {
                let a = CGFloat(col) * .pi / CGFloat(cols) - .pi / 2 - yaw
                let x = rx * sin(a)
                let z = rz * cos(a) + relief * exp(-a * a * 18)
                let socket = exp(-pow((abs(a) - 0.43) * 6, 2) - pow((h + 6) / 5, 2))
                let px = x * front + (z - 9 * socket) * side - 6
                let py = h - 0.08 * x + 1.8 * socket + 0.09 * z
                row.append((px, py))
                if !previous.isEmpty {
                    let last = previous[col]
                    lattice.move(to: CGPoint(x: last.0, y: last.1))
                    lattice.addLine(to: CGPoint(x: px, y: py))
                    if col > 0, col % 2 == 0, h < 18 {
                        lattice.addLine(to: CGPoint(x: previous[col - 1].0, y: previous[col - 1].1))
                    }
                }
            }
            line(row, stone.opacity(h == -12 || h == 9 || h == 21 ? 0.96 : 0.62), compact ? 1.8 : 0.96)
            previous = row
        }
        ctx.stroke(lattice, with: .color(stone.opacity(0.39)), lineWidth: compact ? 1.6 : 0.71)
        let offset = (sin(phase * 3) * 4).rounded() * 2
        rect(-54 + offset, -14, 32, 6, lime)
        rect(-64 + offset, -14, 7, 6, lime.opacity(0.52))
        rect(41 - offset, 0, 13, 8, lime)
        rect(55 - offset, 0, 9, 8, lime.opacity(0.45))
        rect(65 - offset, 0, 7, 8, lime)
        rect(-23, 27, 18, 2, lime)
        if !compact {
            let scan = 47 * cos(phase * 2)
            rect(-49, scan, 98, 0.95, lime.opacity(0.94))
            rect(-50, scan - 1.5, 4, 4, lime)
            for n in 0..<6 {
                let x = reach - 39 + CGFloat(n) * 5
                line([(x, 45), (x + 4, 51)], lime, 2.5)
            }
        }
    }
}

// MARK: - Matrix / rolling LED record and travelling pulse
private extension SkinInk {
    func matrix(_ compact: Bool) {
        let white = Color(hex: "FFF8E9"), ember = Color(hex: "FF5820")
        var cool = Path(), warm = Path(), soft = Path()
        let rings = compact ? 4 : 8
        for band in 0..<rings {
            let t = CGFloat(band) / CGFloat(rings - 1)
            let count = (compact ? 14 : 24) + band * (compact ? 7 : 6)
            let radius = 15 + t * 36
            let drift = phase * 2 + t * 2.3
            for index in 0..<count {
                let a = 2 * CGFloat.pi * CGFloat(index) / CGFloat(count)
                let light = cos(a - drift)
                let r: CGFloat = compact ? 2.6 : (1.13 + 0.38 * light + 0.24 * t)
                let x = radius * cos(a), y = radius * sin(a)
                let led = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                if light > 0.94 && (band >= rings - 2 || band == 0) {
                    warm.addEllipse(in: led)
                } else if light < -0.58 || (band == 2 && index % 2 == 0) {
                    soft.addEllipse(in: led)
                } else {
                    cool.addEllipse(in: led)
                }
            }
        }
        ctx.fill(soft, with: .color(white.opacity(0.34)))
        ctx.fill(cool, with: .color(white.opacity(0.90)))
        ctx.fill(warm, with: .color(ember))
        let beat = pow((cos(phase * 8) + 1) / 2, 4)
        dot(0, 0, 7 + 3 * beat, ember.opacity(0.22))
        dot(0, 0, 4.3 + beat, ember)
        if !compact {
            for s: CGFloat in [-1, 1] {
                var x: CGFloat = 59
                while x < reach - 2 {
                    let a = x * 0.16 - phase * 4
                    let count = Int((1 + cos(a)) * 1.8 * abs(sin(x * 0.09 + phase)))
                    for k in -count...count {
                        dot(s * x, CGFloat(k) * 4, 1.13, count == 3 ? ember : white.opacity(0.62))
                    }
                    x += 4.5
                }
            }
        }
    }
}
