import SwiftUI

// MARK: - REDLINE • Night relay
//
// A four-plane panoramic pixel illustration: screened sky and eclipse,
// transmitter district, its reflection, then the courier and cable harness.
// Construct the plate once at twice the design resolution, not per frame.
// Narrow layouts crop the wings, preserving the scale and horizon of the scene.
private struct NightRelay {
    static let width = 736, height = 248
    private static let ramp: [UInt32] = [
        0x090308FF, 0x1C050EFF, 0x380519FF, 0x5D0921FF, 0x8A0C28FF,
        0xBE102DFF, 0xED223AFF, 0xFF563FFF, 0xFF9160FF, 0xFFCA8DFF, 0xFFE8B2FF
    ]
    var pixels = [UInt8](repeating: 0, count: width * height)
    private var seed: UInt32 = 3481
    typealias Point = (Double, Double)

    init() {
        sky()
        district()
        courier()
    }

    func rgba() -> [UInt32] { pixels.map { Self.ramp[Int($0)].bigEndian } }

    private mutating func rand(_ limit: Int) -> Int {
        seed = seed &* 1664525 &+ 1013904223
        return Int((UInt64(seed) * UInt64(limit)) >> 32)
    }

    // The drawing coordinates are measured from the centreline and the top trim.
    private func x(_ u: Double) -> Int { Int((u * 2).rounded()) + Self.width / 2 }
    private func y(_ v: Double) -> Int { Int((v * 2).rounded()) }

    private mutating func run(_ left: Int, _ right: Int, _ row: Int, _ ink: UInt8) {
        guard row >= 0, row < Self.height else { return }
        let lo = max(0, left), hi = min(right, Self.width)
        guard hi > lo else { return }
        let start = row * Self.width
        for i in lo..<hi { pixels[start + i] = ink }
    }

    private mutating func bar(_ u: Double, _ v: Double, _ w: Double, _ h: Double, _ ink: UInt8) {
        for j in y(v)..<y(v + h) { run(x(u), x(u + w), j, ink) }
    }

    private mutating func disc(_ u: Double, _ v: Double, _ radius: Double, _ ink: UInt8) {
        let r = radius * 2
        for j in -Int(r)...Int(r) {
            let dx = Int(sqrt(max(0, r * r - Double(j * j))))
            run(x(u) - dx, x(u) + dx + 1, y(v) + j, ink)
        }
    }

    private mutating func stroke(_ points: [Point], _ ink: UInt8, _ weight: Double = 0.5) {
        let d = max(0, Int(weight - 0.5))
        for (a, b) in zip(points, points.dropFirst()) {
            let dx = b.0 - a.0, dy = b.1 - a.1
            let steps = max(1, Int(ceil(max(abs(dx), abs(dy)) * 2)))
            for i in 0...steps {
                let t = Double(i) / Double(steps)
                let u = x(a.0 + t * dx), v = y(a.1 + t * dy)
                for j in (v - d)...(v + d) { run(u - d, u + d + 1, j, ink) }
            }
        }
    }

    private mutating func shape(_ p: [Point], _ ink: UInt8) {
        let heights = p.map { y($0.1) }
        guard let lo = heights.min(), let hi = heights.max() else { return }
        var hits: [Int] = []
        for row in lo..<hi {
            hits.removeAll(keepingCapacity: true)
            let v = Double(row) * 0.5
            for i in p.indices {
                let a = p[i], b = p[(i + 1) % p.count]
                if (a.1 > v) != (b.1 > v) {
                    hits.append(x(a.0 + (v - a.1) * (b.0 - a.0) / (b.1 - a.1)))
                }
            }
            hits.sort()
            for i in stride(from: 1, to: hits.count, by: 2) { run(hits[i - 1], hits[i], row, ink) }
        }
    }

    private mutating func sky() {
        // Ordered ink clusters in the penumbra prevent a smooth digital gradient.
        let bayer = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
        for j in 0..<186 {
            for i in 0..<Self.width {
                let dx = Double(i - Self.width / 2 - 31)
                let dy = Double(j - 103)
                let radius = (dx * dx + dy * dy).squareRoot()
                let glow = max(0, 1 - abs(radius - 82) * 0.013)
                let density = 0.16 + 3.6 * pow(Double(j) / 186, 1.6) + 2.5 * glow
                let threshold = Double(bayer[(i & 3) + (j & 3) * 4]) / 16
                pixels[j * Self.width + i] = UInt8(density + threshold)
            }
        }
        for _ in 0..<235 {
            let u = Double(rand(368) - 184), v = Double(rand(75))
            bar(u, v, rand(8) == 0 ? 1 : 0.5, 0.5, UInt8(4 + rand(5)))
        }
        disc(15, 51, 42, 7)
        disc(15, 51, 41, 10)
        disc(16, 51, 40, 9)
        disc(22, 48, 36, 6)
        disc(23, 47, 36, 2)
        disc(23, 47, 35, 1)
        for _ in 0..<44 {
            let u = Double(rand(52)), v = Double(rand(48) + 26)
            if hypot(u - 23, v - 47) < 31 {
                bar(u, v, 0.5, 0.5, UInt8(2 + rand(4)))
            }
        }
        // Cloud shadows cut across the lower arc in thin engraved bands.
        for (u, v, width) in [(19, 55, 18), (44, 33, 47), (37, 60, 72), (-92, 38, 28), (4, 73, 106)] {
            for _ in 0..<49 {
                let offset = rand(width)
                let yy = Double(v) + Double(rand(6)) * 0.5 + Double(offset % 3) * 0.5
                bar(Double(u + offset), yy, Double(rand(17) + 1), 0.5, UInt8(2 + rand(4)))
            }
        }
    }

    private mutating func district() {
        for layer in 0..<3 {
            var u = -184.0
            while u < 184 {
                let w = Double(2 + rand(4 + layer * 3))
                let h = Double(7 + rand(21 - layer * 5) + (abs(u) > 65 ? rand(30) : 0))
                let v = 93 - h
                let tone = UInt8(3 - layer)
                bar(u, v, w, h, tone)
                bar(u, v, w * 0.4, 0.5, tone + 3)
                bar(u + 1, v - 2, 1, 2, tone)
                if rand(4) == 0 { bar(u + w * 0.5, v - 5, 0.5, 6, tone) }
                for row in 1..<Int(h / 2) {
                    for col in 0..<Int(w / 2) where rand(3) == 0 {
                        bar(u + Double(col) * 2, v + Double(row) * 2, 1, 0.5, tone + UInt8(rand(6)))
                    }
                }
                u += w + Double(rand(4))
            }
        }

        for (x, top): (Double, Double) in [(61, 21), (73, 41), (110, 6), (-117, 25), (151, 8)] {
            let h = 93 - top
            shape([(x - 2, top + 9), (x + 3, top + 9), (x + 6, 93), (x - 6, 93)], 0)
            bar(x, top - 7, 0.5, h, 0)
            bar(x - 0.5, top - 8, 1.5, 1, 10)
            bar(x - 1.5, top, 3, 22, 1)
            bar(x - 2, top + 11, 1, 30, 7)
            bar(x, top + 7, 1, 12, 5)
            for j in 0...4 { bar(x, top + Double(j * 2) + 7, 1, 0.5, 9) }
            for i in 0..<Int(h / 7) {
                let v = top + 6 + Double(i) * 7
                bar(x - 4, v, 8, 1, 0)
                bar(x - 4, v, 3, 0.5, 7)
                bar(x + 1, v + 2, 1, 2, i % 3 == 0 ? 5 : 3)
            }
            stroke([(x - 16, 91), (x, top + 2), (x + 17, 91)], 1)
        }

        // Low light reflected in staggered, broken horizontal lines on the bay.
        for j in 186..<Self.height {
            let k = j - 186
            let row = 184 - k / 2
            for i in 0..<Self.width {
                let source = min(Self.width - 1, max(0, i + rand(5 + k / 4) - k / 8))
                let reflected = pixels[row * Self.width + source]
                pixels[j * Self.width + i] = j % 3 == 0 ? 0 : reflected / 2
            }
            let centre = Self.width / 2 + 25
            let left = centre - rand(36 + k)
            run(left, left + rand(40), j, UInt8(rand(7)))
        }
        bar(-184, 92, 368, 1, 0)
        for _ in 0..<90 {
            bar(Double(rand(368) - 184), 91.5, Double(rand(6)), 0.5, UInt8(3 + rand(7)))
        }
        for edge: Double in [89, 127, 164] {
            bar(edge, 0, 5, 124, 0)
            bar(edge, 0, 0.5, 124, 4)
            for j in 0...12 {
                bar(edge, 8 * Double(j), 3, 0.5, 3)
            }
            stroke([(edge + 5, 112), (edge + 37, 75), (edge + 37, 112)], 0, 2.5)
            for i in 0...2 {
                let y = Double(i * 7)
                stroke([(edge, y), (edge + 7, y + 12), (edge + 17, y + 16), (edge + 27, y + 15),
                        (edge + 37, y + 6)], 0, 1)
            }
        }
        bar(30, 118, 154, 6, 0)
        bar(52, 107, 132, 1, 0)
        for i in 0...12 { bar(52 + Double(i * 12), 107, 1, 12, 0) }
        stroke([(25, 124), (43, 107), (52, 107)], 0, 1.5)
    }

    private mutating func courier() {
        // High-tension umbilicals recede toward the signal gantry at the left.
        for i in 0..<13 {
            let v = Double(i) * 7
            let cable: [Point] = [(-44, 29 + v / 4), (-64, 19 + v / 2), (-83, -20 + v),
                         (-92, -21 + v), (-125, 33 + v), (-184, 20 + v)]
            stroke(cable, 0, i % 3 == 0 ? 4.5 : 1.5)
            stroke(cable, UInt8(2 + i % 3))
        }
        for k in 0..<5 {
            let x = -79.0 - Double(k) * 22
            bar(x, 0, 7, 124, 0)
            bar(x + 6, 0, 1, 52, 3)
            bar(x - 2, 48, 11, 18, 0)
            bar(x - 1, 50, 8, 2, 5)
            for j in 0..<9 { bar(x - 1, 55 + Double(j) * 2, 6, 0.5, 3) }
        }
        let shell: [Point] = [
            (-84,124),(-75,98),(-60,83),(-44,76),(-39,62),(-54,52),(-59,44),(-59,29),
            (-53,18),(-42,11),(-25,7),(-14,8),(-4,13),(2,19),(5,28),(5,35),(2,38),
            (3,41),(9,49),(9,51),(5,52),(4,55),(6,57),(3,59),(4,61),(2,63),
            (1,68),(-1,70),(-14,69),(-14,76),(-11,81),(-10,88),(1,98),(13,124)
        ]
        shape(shell, 0)
        // Amber edge light narrows across the temples and pools on the cheekbone.
        shape([(-18,16),(2,19),(5,28),(5,35),(2,38),(3,41),(9,49),(9,51),(5,52),
               (4,55),(6,57),(3,59),(4,61),(2,63),(1,68),(-1,70),(-14,68),(-31,53),
               (-31,38),(-18,33)], 6)
        shape([(-5,24),(2,26),(4,35),(1,38),(2,41),(8,50),(4,51),(3,55),(-3,53),
               (-7,47),(-15,48),(-21,43),(-14,28)], 8)
        shape([(-7,42),(1,41),(8,50),(2,49),(-1,47),(-4,47),(-12,46)], 10)
        shape([(-8,52),(2,54),(5,56),(-3,56),(-11,54)], 9)
        shape([(-8,59),(3,60),(1,67),(-2,69),(-9,66),(-16,60)], 8)
        stroke([(-1,62),(1,62),(0,66),(-2,67),(-5,67)], 10, 1.5)
        shape([(-10,58),(-3,56.5),(6,57),(3,58.5),(-3,58)], 1)
        stroke([(-7,50),(-3,50),(0,52),(4,52)], 2, 1)
        stroke([(-18,46),(-12,50),(-8,54),(-11,60),(-6,66)], 3)
        stroke([(-14,47),(-10,49),(-8,49)], 10)
        // Inset optical module, swept brow and a thin illuminated slit.
        shape([(-28,29),(-17,28),(-8,31),(5,33),(5,36),(0,40),(-9,44),(-22,40)], 0)
        shape([(-19,33),(-9,34),(3,36),(-2,39),(-13,38)], 4)
        stroke([(-17,35),(-7,37),(1,37)], 7, 1.5)
        bar(-9, 36.5, 8, 1.5, 10)
        bar(-3, 34, 1, 6, 9)
        stroke([(-14,41),(-9,43),(-5,42)], 7)
        // Crown plates, venting and a diagonal seam.
        shape([(-59,30),(-52,18),(-42,11),(-25,7),(-14,8),(-4,13),(2,19),(5,28),(-3,22),
               (-19,19),(-41,22)], 3)
        shape([(-52,18),(-42,11),(-25,7),(-14,8),(-4,13),(2,19),(-14,14),(-36,14)], 6)
        shape([(-40,11),(-25,7),(-14,8),(-5,13),(-18,10)], 9)
        stroke([(-54,23),(-41,16),(-22,13),(-13,14),(0,21)], 0, 2)
        stroke([(-30,9),(-21,15),(-18,23),(-10,29),(5,31)], 0, 1.5)
        shape([(-42,26),(-24,19),(-19,19),(-16,25),(-12,31),(-14,37),(-24,34),(-35,39)], 1)
        stroke([(-27,19),(-19,18),(-15,25),(-12,32)], 5)
        for i in 0..<7 {
            let u = -40 + Double(i) * 2.5
            stroke([(u, 24 - Double(i) * 0.5), (u + 1, 28 - Double(i) * 0.5)], 4, 1)
        }
        for i in 0..<8 {
            let u = -48.0 + Double(i) * 3
            stroke([(u,16), (u - 9,25), (u - 22,29 + Double(i)), (u - 32,15)], UInt8(i % 3 + 1))
        }
        // Hinged face guard and a flexible seal trailing from the jaw.
        shape([(-34,42),(-23,41),(-13,50),(-15,56),(-5,65),(-8,69),(-26,63),(-39,54)], 0)
        stroke([(-30,44),(-24,43),(-15,50),(-17,56),(-6,67)], 5, 1.5)
        stroke([(-23,47),(-18,51),(-21,58),(-13,65)], 7)
        stroke([(-20,44),(-13,50),(-15,56),(-4,66)], 9)
        for i in 0..<5 {
            let u = -29 + Double(i) * 2
            stroke([(u,51 + Double(i)),(u - 1,57 + Double(i))], 3, 1.5)
        }
        for i in 0..<5 {
            let k = Double(i) * 1.7
            stroke([(-38 + k,50),(-29 + k,65),(-31 + k,76),(-23 + k,89)], UInt8(i % 2 + 3), 1)
        }
        for i in 0...5 {
            let v = 64.0 + Double(i) * 2
            stroke([(-34,v),(-23,v + 4),(-18,v + 4)], 1, 1.5)
        }

        for i in 0..<7 {
            let k = Double(i) * 5
            let loom = [(-42, 41 + k / 4),(-53 - k, 37 + k / 3),(-65 - k, 51 + k / 3),
                        (-71 - k, 76 + k),(-95 - k, 97 + k),(-160, 82 + k)]
            stroke(loom, 0, 4.5)
            stroke(loom, UInt8(2 + i % 3), 1)
        }
        for (r, ink): (Double, UInt8) in [(15,0),(13.5,4),(12,0),(10,2),(9,0),(7,5),(6.5,0),(4,2),(2,6)] {
            disc(-39, 40, r, ink)
        }
        for i in 0..<24 {
            let a = Double(i) * .pi / 12
            let radius = i % 3 == 0 ? 13.5 : 12
            stroke([(-39 + cos(a) * 10, 40 + sin(a) * 10),
                    (-39 + cos(a) * radius, 40 + sin(a) * radius)], i % 3 == 0 ? 7 : 4)
        }
        stroke([(-56,36),(-45,36),(-39,40),(-40,46),(-55,49)], 0, 2)
        bar(-55, 39, 12, 1, 7)
        bar(-43, 39, 5, 1, 10)

        // Foreshortened jacket and illuminated front lip.
        shape([(-22,66),(-6,69),(-10,75),(-7,84),(-22,84)], 0)
        stroke([(-15,69),(-8,69),(-11,77),(-9,82)], 4)
        for i in 0...3 { bar(-17, 71 + Double(i * 2), 5, 0.5, 3) }
        shape([(-106,124),(-75,94),(-49,81),(-57,64),(-55,60),(-21,82),(-10,81),(-6,97),
               (10,109),(17,124)], 0)
        shape([(-58,62),(-28,80),(-20,85),(-11,84),(-6,99),(-27,91),(-51,77)], 3)
        stroke([(-57,61),(-25,81),(-21,82),(-11,81),(-5,97),(12,111),(17,124)], 6, 2)
        stroke([(-27,80),(-21,82),(-11,81),(-5,97),(12,111)], 9)
        shape([(-88,105),(-67,90),(-48,83),(-27,97),(-51,91),(-69,95)], 4)
        shape([(-76,97),(-52,83),(-42,87),(-63,91)], 6)
        shape([(-73,100),(-54,95),(-42,96),(-34,100),(-50,98)], 2)
        stroke([(-98,120),(-75,99),(-57,93),(-32,100),(-16,124)], 3)
        stroke([(-12,102),(-5,102),(9,114),(14,124)], 5, 1.5)
        for i in 0..<6 {
            let u = Double(i) * 1.6
            stroke([(-25 + u,89),(-23 + u,93)], 0)
        }
        // Distressed printing along metal plates; avoid sprinkling over the sky.
        for _ in 0..<5500 {
            let i = x(-72) + rand(164), j = y(7) + rand(231)
            let k = j * Self.width + i
            let ink = pixels[k]
            if ink >= 2 && ink < 9 && (i + j) % 2 == 0 { pixels[k] = ink - 2 }
        }
    }
}

extension SkinInk {
    private static let relayImage: CGImage? = {
        let rgba = NightRelay().rgba()
        let bytes = rgba.withUnsafeBytes { Data($0) }
        guard let provider = CGDataProvider(data: bytes as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let format = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        return CGImage(width: NightRelay.width, height: NightRelay.height,
                       bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: 4 * NightRelay.width,
                       space: space, bitmapInfo: format, provider: provider,
                       decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }()

    func redline(_ compact: Bool) {
        guard let image = Self.relayImage else { return }
        let width = CGFloat(NightRelay.width) / 2
        let height = CGFloat(NightRelay.height) / 2
        // The smallest header uses a closer crop of the same plate, not a badge.
        let zoom: CGFloat = compact ? 1.48 : max(1, 2 * reach / width)
        var painter = ctx
        painter.scaleBy(x: zoom, y: zoom)
        if compact { painter.translateBy(x: 13, y: 22) }
        painter.draw(image, in: CGRect(x: -width / 2, y: -height / 2, width: width, height: height),
                     interpolation: .high)

        let flare = Color(hex: "FFECC4")
        let ember = Color(hex: "FF493E")
        let glow = 0.5 + 0.5 * cos(phase * 3)
        painter.fill(Path(CGRect(x: -10, y: -25.5, width: 9, height: 1.5)),
                     with: .color(flare.opacity(0.36 + glow * 0.64)))
        let node = CGPoint(x: -4, y: -25)
        painter.fill(Path(ellipseIn: CGRect(x: -13, y: -34, width: 18, height: 18)),
                     with: .radialGradient(Gradient(colors: [ember.opacity(0.52 * glow), .clear]),
                                          center: node, startRadius: 1, endRadius: 8))
        guard !compact else { return }
        // A signal travels up a cable to the headset; the relay replies across the bay.
        let route: [XY] = [(-71, 14), (-65, -11), (-53, -25), (-42, -21)]
        let step = abs(phase) / .pi * 2
        let fraction = step - floor(step)
        let p = fraction * 3
        let i = min(2, Int(p))
        let t = p - CGFloat(i)
        let x = route[i].0 * (1 - t) + route[i + 1].0 * t
        let y = route[i].1 * (1 - t) + route[i + 1].1 * t
        let alpha = Double(sin(fraction * .pi))
        painter.fill(Path(CGRect(x: x - 1, y: y - 1, width: 2, height: 2)), with: .color(flare.opacity(alpha)))
        for (u, v) in [(61.0, -49.0), (73.0, -29.0)] {
            let light = 0.5 + 0.5 * cos(phase * 4 + u)
            let point = CGPoint(x: u, y: v)
            painter.fill(Path(ellipseIn: CGRect(x: u - 6, y: v - 6, width: 12, height: 12)),
                         with: .radialGradient(Gradient(colors: [ember.opacity(light), .clear]),
                                              center: point, startRadius: 0, endRadius: 6))
            painter.fill(Path(CGRect(x: u - 1, y: v - 1, width: 2, height: 1.5)), with: .color(flare))
        }
    }
}
