import SwiftUI

extension SkinInk {
    // A machined dial with a travelling amber pulse. Dots are sized for
    // the final view, not an upscaled pixel texture. No simulated readings.
    func matrix() {
        let ivory = Color(hex: "FFF1D6")
        let copper = Color(hex: "FF6022")
        halo(copper.opacity(0.12), 60)
        dot(0, 0, 51, Color(hex: "080706"))
        ring(0, 0, 51, ivory.opacity(0.17), 0.65)
        var lamps = MatrixLamps()

        // The leading lip of each groove catches light from the upper left.
        // Even pitch along the circumference keeps the torus open at the hub.
        let tracks = 14
        let pitch: CGFloat = 2.55
        for row in 0..<tracks {
            let fraction = (CGFloat(row) + 0.5) / CGFloat(tracks)
            let normal = 2 * fraction - 1
            let depth = sqrt(1 - normal * normal)
            let radius = 11 + fraction * 35
            let count = Int((radius * 2 * .pi / pitch).rounded())
            for i in 0..<count {
                let angle = (.pi * 2) * (CGFloat(i) + CGFloat(row) * 0.38) / CGFloat(count)
                let x = cos(angle)
                let y = sin(angle)
                let light = (depth * 0.56 - normal * (0.46 * x + 0.64 * y))
                let glint = cos(angle * 2 + 1.25 - depth * 2.5 + phase)
                let power = 0.37 + light * 0.54 + glint * 0.19
                let pulse = cos(angle - phase + depth * 1.4 - fraction * 0.6)
                let warm = pulse > 0.84 || (row == 0 && pulse > 0)
                let intensity = warm ? max(0.68 + (pulse - 0.84) * 1.9, power) : power
                let size = pitch * (0.22 + 0.18 * min(1, max(0, intensity)))
                lamps.add(x * radius, y * radius, size, intensity, warm)
            }
        }

        ring(0, 0, 7.5, copper.opacity(0.5), 0.85)
        dot(0, 0, 4.2, copper)
        dot(-0.7, -0.7, 2.3, Color(hex: "FFBA68"))
        lamps.paint { path, warm, alpha in
            ctx.fill(path, with: .color((warm ? copper : ivory).opacity(alpha)))
        }
    }
}

// A fixed palette bounds the number of fills regardless of the lamp count.
private struct MatrixLamps {
    private var tones = Array(repeating: Path(), count: 16)

    mutating func add(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ power: CGFloat, _ warm: Bool) {
        let tone = min(7, max(0, Int(power * 8))) + (warm ? 8 : 0)
        tones[tone].addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }

    func paint(_ fill: (Path, Bool, Double) -> Void) {
        for (i, path) in tones.enumerated() {
            fill(path, i >= 8, Double(i % 8 + 1) / 8)
        }
    }
}
