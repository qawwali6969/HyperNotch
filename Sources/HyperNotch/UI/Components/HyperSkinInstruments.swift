import SwiftUI

/// The plate shows an imaginary optical print, not a camera feed. Bake the
/// phosphor grain and radial iris fibres only once, even with animation on.
private enum OpticalPrint {
    static let side = 384
    static let image: CGImage? = {
        let bytes = Data(pixels()) as CFData
        guard let data = CGDataProvider(data: bytes) else { return nil }
        return CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider: data, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }()

    private static func taper(_ u: Double) -> Double {
        let t = min(max(u, 0), 1)
        return t * t * (3 - 2 * t)
    }

    private static func shade(_ x: Double, _ y: Double) -> Double {
        // Different splines for each lid; offset the inner canthus.
        let a = x - 0.02
        let ridge = y - x * 0.065
        let top = -0.284 + a * a * (0.425 - 0.048 * x)
        let bottom = 0.354 - a * a * (0.248 + 0.01 * x) - 0.051 * x
        let upper = ridge - top, lower = bottom - ridge
        if upper > 0 && lower > 0 {
            let dx = x - 0.012, dy = y - 0.008
            let r = sqrt(dx * dx + dy * dy)
            var tone = (0.99 - 0.48 * abs(x)) * (0.34 + 0.66 * taper(upper * 5))
            if r < 0.382 {
                let theta = atan2(dy, dx)
                let stria = theta + 0.023 * sin(7 * theta + r * 19)
                let fibres = 0.14 * cos(71 * stria) + 0.09 * cos(115 * theta + 36 * r)
                let collarette = 0.24 + 0.012 * cos(18 * theta) + 0.009 * cos(33 * theta)
                let ring = 0.21 * taper(1 - abs(r - collarette) * 34)
                let pigment = 0.24 + fibres + ring + 0.105 * sin(theta * 15 + 14 * r)
                tone = 0.005 + pigment * taper((r - 0.155) * 42) * taper((0.36 - r) * 20)
                tone *= 0.22 + 0.84 * taper(upper * 3.1)
                // Corneal reflections: a split window and a smaller rim light.
                let u = x + 0.132 + 0.27 * y, v = y + 0.104 - 0.22 * x
                if abs(u) < 0.083 && abs(v) < 0.061 && abs(u) > 0.008 { tone = 1.12 }
                if (x - 0.19) * (x - 0.19) + (y + 0.022) * (y + 0.022) < 0.0012 { tone = 0.97 }
                tone += 0.29 * taper(1 - abs(r - 0.321) * 59) * taper((x - 0.18) * 12)
            }
            return tone * taper(upper * 24) * taper(lower * 25)
        }
        if upper <= 0 {
            let crease = upper + 0.164 + 0.025 * sin(x * 4)
            var tone = 0.63 * taper(-upper * 7) - 0.52 * taper(1 - abs(crease) * 10)
            tone += 0.34 * taper(-ridge - 0.38)
            // Curved lashes and a soft, uneven brow.
            let strand = 67 * x + upper * (43 * x - 7) - 48 * upper * upper
            let hair = cos(strand + 0.85 * sin(strand * 0.74) + 0.24 * cos(strand * 1.6))
            tone *= 1 - 0.76 * taper(1 + upper * 3.8 + 0.2 * sin(strand * 0.65)) * taper(0.52 + hair)
            let brow = ridge + 0.729 + 0.12 * sin(2.5 * x + 2.3)
            tone *= 1 - 0.97 * taper(1.65 - abs(brow) * 6.1 + 0.1 * sin(124 * x - 50 * y))
            return tone
        }
        let rim = 0.46 * taper(1 - abs(lower + 0.029) * 48)
        let hair = cos(x * 84 + 50 * lower * x + 0.94 * sin(x * 35) - 9 * lower)
        let lash = 0.40 * taper(1 + lower * 5.7 + 0.2 * cos(x * 32)) * taper(2 * hair - 0.43)
        let crease = 0.26 * taper(1 - abs(lower + 0.175 + x * 0.058) * 10)
        return 0.25 + 0.67 * taper(-lower * 2.7) + rim - lash - crease
    }

    static func pixels() -> [UInt8] {
        var grain: UInt32 = 0x39_56_44
        var bytes = [UInt8]()
        bytes.reserveCapacity(side * side * 4)
        for row in 0..<side {
            let y = (Double(row) + 0.5) * 2 / Double(side) - 1
            for column in 0..<side {
                let x = (Double(column) + 0.5) * 2 / Double(side) - 1
                grain = grain &* 1_664_525 &+ 1_013_904_223
                let noise = Double(grain >> 16) / 65535 - 0.5
                let source = shade(x, y) * (1 - 0.19 * (x * x + y * y))
                let ink = taper(1.22 * source + (0.15 + 0.41 * source) * noise)
                let light = ink * (row.isMultiple(of: 6) ? 0.64 : 1)
                bytes.append(UInt8(3 + 208 * light))
                bytes.append(UInt8(12 + 235 * light))
                bytes.append(UInt8(25 + 230 * light))
                bytes.append(255)
            }
        }
        return bytes
    }
}

extension SkinInk {
    /// Optical contact sheet. Separate close-up artwork in the camera wing;
    /// the wide card has room for the circuit die, contacts and graticule.
    func blueprint(_ compact: Bool) {
        let frost = Color(hex: "CDF6FF")
        let cyan = Color(hex: "80C4FF")
        let blue = Color(hex: "488BEE")
        let well = Color(hex: "051326")
        if compact {
            halo(blue.opacity(0.42), 92)
            if let image = OpticalPrint.image {
                ctx.draw(image, in: CGRect(x: -49, y: -49, width: 98, height: 98))
            }
            for side: CGFloat in [-1, 1] {
                let x = side * 58
                line([(x, -38), (x, -49), (side * 43, -49)], frost, 3)
                line([(x, 38), (x, 49), (side * 43, 49)], frost, 3)
                for k in -2...2 {
                    let y = CGFloat(k * 13)
                    line([(x, y), (x + side * 18, y), (side * reach, 1.8 * y)], cyan, 2.4)
                }
            }
            return
        }

        let edge = reach - 7
        let pane = min(95, edge - 5)
        let left = -pane - 5
        let top = -8 - pane / 2
        let rim = cyan.opacity(0.55)
        let scanY = top + pane * (0.5 + 0.46 * sin(phase * 2))
        rect(-reach, -62, reach * 2, 124, well)
        halo(blue.opacity(0.32), reach)
        box(-edge, -56, edge * 2, 112, rim, 0.8)
        rect(-0.5, -56, 1, 112, rim)
        if let image = OpticalPrint.image {
            ctx.draw(image, in: CGRect(x: left, y: top, width: pane, height: pane))
        }
        box(left, top, pane, pane, cyan, 0.85)
        for x in [left, -5] {
            for y in [top, top + pane] {
                rect(x - 1, y - 1, 2, 2, frost)
            }
        }
        // Keep the central gaze visible through the moving plate.
        rect(left, scanY - 2, pane, 4, blue.opacity(0.19))
        rect(left, scanY, pane, 0.79, frost.opacity(0.67))
        rect(left, scanY - 0.84, 4, 2.4, frost)
        rect(-9, scanY - 0.84, 4, 2.4, frost)

        let extra = left + edge
        if extra > 22 {
            // A bank of small exposure bars and a secondary polar register.
            let hub = -edge + extra / 2
            let radius = min(extra * 0.38, 16)
            box(-edge + 3, -50, extra - 6, 45, rim)
            for i in 1...5 { ring(hub, -28, CGFloat(i) * radius / 5, rim, 0.6) }
            for i in 0..<16 {
                let angle = CGFloat(i) * .pi / 8
                dot(hub + radius * cos(angle), -28 + radius * sin(angle), 0.85, frost)
            }
            cross(hub, -28, radius * 0.71, frost)
            for n in 0..<9 {
                let y = CGFloat(n * 4)
                let exposure = 1 - CGFloat(n) / 14
                rect(-edge + 4, y, (extra - 8) * exposure, 2, cyan.opacity(Double(exposure)))
            }
        }

        // Backplane traces terminate at the pin rows on the optical chip.
        let cx = edge * 0.44 + 4
        let cy: CGFloat = -12
        let half = min(18, edge * 0.185)
        var circuits = Path(), pads = Path(), leads = Path()
        func wire(_ points: [XY]) {
            guard let first = points.first else { return }
            circuits.move(to: CGPoint(x: first.0, y: first.1))
            for (x, y) in points.dropFirst() { circuits.addLine(to: CGPoint(x: x, y: y)) }
        }
        for side: CGFloat in [-1, 1] {
            for index in 0..<12 {
                let offset = (CGFloat(index) - 5.5) * half / 6.5
                let end = side < 0 ? 6 : edge - 6
                let pitch = offset * 0.82
                let corner = cx + side * (half + 6)
                let via = cy + offset + pitch
                wire([(cx + side * half, cy + offset), (corner, cy + offset),
                      (corner + side * abs(pitch), via), (end, via)])
                pads.addEllipse(in: CGRect(x: end - 1.0, y: via - 1, width: 2, height: 2))
                let z = cy + side * (half + 7)
                let track = cx + offset + pitch
                wire([(cx + offset, cy + side * half), (cx + offset, z),
                      (track, z + side * abs(pitch)), (track, side < 0 ? -53 : 37)])
                leads.addRect(CGRect(x: cx + offset - 0.52, y: cy + side * (half + 1.8) - 2,
                                     width: 1.04, height: 4))
                leads.addRect(CGRect(x: cx + side * (half + 1.8) - 2, y: cy + offset - 0.52,
                                     width: 4, height: 1.04))
            }
        }
        ctx.stroke(circuits, with: .color(blue.opacity(0.24)), lineWidth: 2.1)
        ctx.stroke(circuits, with: .color(cyan.opacity(0.84)), lineWidth: 0.62)
        ctx.stroke(pads, with: .color(frost), lineWidth: 0.85)
        ctx.fill(leads, with: .color(frost))
        rect(cx - half, cy - half, 2 * half, 2 * half, well)
        box(cx - half, cy - half, 2 * half, 2 * half, cyan, 1.25)
        let die = half * 0.63
        box(cx - die, cy - die, 2 * die, 2 * die, blue)
        for n in 0..<6 {
            let x = cx + die * (CGFloat(n) - 2.5) / 3.4
            rect(x - 0.65, cy - die * 0.81, 1.3, die * 1.62, n.isMultiple(of: 3) ? blue : frost)
        }
        dot(cx - half + 2.9, cy - half + 2.9, 1.1, frost)
        for i in 0..<4 {
            let x = edge - 12 - CGFloat(i) * 5
            box(x - 1.3, -50, 2.6, 6, rim)
            rect(x - 1.3, -46, 2.6, 1.4, frost)
        }
        for i in 0..<3 {
            let y = CGFloat(i * 6) + 20
            box(6, y, cx - half - 9, 3, cyan)
            box(cx + half + 7, y, edge - cx - half - 12, 3, rim)
            rect(edge - 10, y, 4, 3, frost)
        }
        let x = cx + (edge - cx - half - 11) * (1 + sin(phase * 3)) * 0.5 + half + 4
        rect(x - 1.5, cy, 4, 1.6, frost)

        // Two traces on one fine graticule; hand-drawn ornaments, never data.
        let w = edge - 3
        rect(-edge, 42, 2 * edge, 0.8, rim)
        for x in stride(from: -w, to: w, by: 6) {
            rect(x, 42, 0.5, 13, blue.opacity(0.55))
        }
        for direction: CGFloat in [-1, 1] {
            var wave: [XY] = []
            for u in stride(from: -w, through: w, by: 1) {
                let c = sin(0.085 * u + phase * direction * 2)
                wave.append((u, 49 + direction * c * (3.3 + 1.25 * cos(0.2 * u))))
            }
            line(wave, direction < 0 ? cyan : frost, 0.78)
        }
    }
}
