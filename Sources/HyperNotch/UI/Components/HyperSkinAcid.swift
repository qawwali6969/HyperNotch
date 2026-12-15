import SwiftUI

extension SkinInk {
    // An engraved bust, not a camera feed. Cross-sections follow the cranium,
    // orbital ridge, nose, mouth and jaw. The neck is a separate surface.
    private static let acidProfile: [(CGFloat, CGFloat, CGFloat)] = [
        (-56, -1, 1), (-55, -10, 8), (-52, -18, 16), (-48, -24, 22),
        (-43, -29, 27), (-38, -32, 30), (-32, -34, 32), (-25, -35, 33),
        (-19, -35, 34), (-16, -35, 34), (-12, -34, 32), (-9, -33, 33),
        (-5, -32, 36), (-2, -30, 38.5), (0, -28, 38), (1.5, -26, 34),
        (4, -23, 33), (6, -20, 34), (7.3, -19, 32.5), (9, -18, 33.5),
        (11, -16, 32), (13, -15, 31), (16, -13, 32), (19, -10, 32),
        (22, -4, 30), (23.5, 2, 27), (24, 9, 23)
    ]

    private static func acidHeight(_ x: CGFloat, _ y: CGFloat) -> CGFloat? {
        guard let n = acidProfile.firstIndex(where: { $0.0 >= y }), n > 0 else { return nil }
        let (a, l, r) = acidProfile[n - 1], (b, u, v) = acidProfile[n]
        let k = (y - a) / (b - a)
        let left = l + (u - l) * k, right = r + (v - r) * k
        guard x >= left, x <= right else { return nil }
        func bump(_ cx: CGFloat, _ cy: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGFloat {
            let dx = (x - cx) / w, dy = (y - cy) / h
            return exp(-dx * dx - dy * dy)
        }
        var z = sqrt((x - left) * (right - x))
        z += 4 * bump(15, -18, 12, 4) - 6 * bump(16, -11, 8, 4)
        z += 3 * bump(16, -10, 5, 2) + 4 * bump(11, -3, 10, 6)
        z += 6 * bump(28, -6, 4, 10) + 4 * bump(26, 0, 4, 2)
        z -= 3 * bump(28, 1, 3, 1) + 3 * bump(10, 7, 8, 8)
        z += 3 * bump(27, 6, 7, 1.6) + 3 * bump(27, 9, 6, 1.6)
        z += 5 * bump(23, 17, 8, 5)
        z += 6 * bump(-18, -6, 6, 10) - 6 * bump(-18, -6, 4, 7)
        return z
    }

    // Batch by ink density, so changing the scan position never rebuilds the relief.
    private static let acidEtching: [Path] = {
        var tones = Array(repeating: Path(), count: 12)
        let pitch: CGFloat = 0.55
        var seed: UInt32 = 312
        for j in -101...98 {
            let y = CGFloat(j) * pitch
            for i in -98...90 {
                let x = CGFloat(i) * pitch
                let light: CGFloat, z: CGFloat
                if let h = acidHeight(x, y) {
                    z = h
                    let dx = (acidHeight(x + pitch, y) ?? 0) - h
                    let dy = (acidHeight(x, y + pitch) ?? 0) - h
                    light = max(0, (0.83 * -dx + 0.54 * dy + 0.025) / sqrt(dx*dx + dy*dy + pitch*pitch))
                } else {
                    let flare = max(0, y - 38)
                    let t = (x + 6) / (17 + 2.2 * flare)
                    guard y >= 4, abs(t) < 1 else { continue }
                    z = 16 * sqrt(1 - t*t)
                    light = max(0, 0.9 * t + 0.17 * sin(t*10 + y*0.09)) * min(1, max(0, (y-21)/14))
                }
                seed = seed &* 1664525 &+ 1013904223
                let grain = CGFloat(seed >> 16) / 65535
                let longitude = abs(sin((x - z*0.54) * 1.05))
                let latitude = abs(sin((y + z*0.28) * 1.34))
                let wire: CGFloat = longitude < 0.29 || latitude < 0.38 ? 0.28 : 0
                let inSocket = y > -13 && y < -9 && x > 10 && x < 22
                let ink = (inSocket ? -0.36 : 0.03) + wire + light * 0.95 + (grain - 0.5) * 0.48
                let tone = min(11, max(0, Int(ink * 11)))
                tones[tone].addRect(CGRect(x: x, y: y, width: pitch + 0.08, height: pitch + 0.08))
            }
        }
        return tones
    }()

    func acid(_ compact: Bool) {
        if compact {
            var inner = ctx
            inner.scaleBy(x: 0.88, y: 0.88)
            SkinInk(ctx: inner, reach: reach / 0.88, phase: phase).acid(false)
            return
        }
        let acid = Color(hex: "DAFF00"), paper = Color(hex: "F5F5E9")
        let faint = paper.opacity(0.19)
        for i in -4...4 {
            let x = CGFloat(i) * 19
            line([(x,-53),(x,54)], faint, 0.38)
        }
        for i in -2...2 {
            let y = CGFloat(i) * 19
            line([(-80,y),(80,y)], faint, 0.38)
        }
        for n in 0..<48 {
            let x = CGFloat((n * 337) % 71) - 36
            let y = CGFloat((n * 23) % 78) - 40
            let w = CGFloat((n * 11) % 33 + 23)
            rect(x-w/2,y,w, n%4 == 0 ? 2.4 : 0.6,paper.opacity(n%5 == 0 ? 0.30 : 0.12))
        }
        let dx = sin(phase*2) * 2
        rect(35 + dx,-32,25,7,acid)
        rect(42 + dx,-25,8,8,acid.opacity(0.6))
        rect(51 + dx,-32,3,7,Color(hex:"202300"))
        box(34,-36,31,23,acid.opacity(0.49),0.45)
        for (index, path) in Self.acidEtching.enumerated() {
            let ink = index == 0 ? Color(hex: "080907") : paper.opacity(Double(index)/11)
            ctx.fill(path, with: .color(ink))
        }
        line([(10,-10.4),(14,-11.8),(20,-11.9),(23,-10.2)],Color(hex:"131410"),1.0)
        line([(12,-9.8),(17,-9.2),(22,-10)],paper.opacity(0.66),0.55)
        dot(17.5,-10.5,1.45,Color(hex: "060705").opacity(0.72))
        dot(18,-11,0.44,paper)
        line([(19,8.2),(26,6.8),(29,7.5),(33,7.3)],Color(hex:"090A09"),1.15)
        line([(25,1),(28,0),(31,1)],Color(hex:"090A09"),1.1)
        rect(-57-dx,-12,26,5,acid)
        rect(-29-dx,-12,5,5,acid.opacity(0.6))
        for i in 0..<30 {
            let y = CGFloat(i) * 1.48 + 2
            rect(-72,y, i%3 == 0 ? 10 : 7, i%4 == 0 ? 1.15 : 0.48,paper.opacity(0.66))
        }
        box(49,10,32,20,acid.opacity(0.65),0.6)
        rect(49,10,32,20,acid.opacity(0.12))
        for i in 0..<4 {
            let y = CGFloat(i) * 3.4 + 14
            rect(53,y,CGFloat(15-i*3),0.9,acid.opacity(0.76))
            rect(73,y,4,0.9,paper)
        }
        for (x,y): XY in [(-61,-38),(28,-51),(69,-4),(-34,35),(68,50)] {
            cross(x,y,2.4,paper.opacity(0.86))
        }
        for i in 0..<19 {
            let y = CGFloat(i) * 2.15 - 20
            let length: CGFloat = i % 6 == 0 ? 5.5 : 1.8
            line([(reach - 8 - length,y),(reach - 8,y)],paper.opacity(0.55),0.58)
        }
        let scan = 40 * sin(phase * 2)
        rect(-43,scan,88,0.57,acid.opacity(0.6))
        rect(-45,scan-1,3,2,acid)
    }
}
