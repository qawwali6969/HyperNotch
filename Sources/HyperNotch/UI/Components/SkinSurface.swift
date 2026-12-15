import AppKit
import SwiftUI

/// The hosting view supplies a native-resolution bitmap or screen context.
/// Keep rendering on Quartz: offscreen test hosts need no Metal device.
@MainActor
struct SkinSurface: NSViewRepresentable {
    typealias Paint = @MainActor (inout SkinPainter, CGSize) -> Void
    let paint: Paint

    func makeNSView(context: Context) -> SurfaceView {
        let view = SurfaceView(frame: .zero)
        view.setAccessibilityElement(false)
        view.paint = paint
        return view
    }

    // Like Canvas, decoration consumes its proposal, not an intrinsic image size.
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: SurfaceView, context: Context) -> CGSize? {
        let size = proposal.replacingUnspecifiedDimensions()
        guard size.width.isFinite, size.height.isFinite else { return nil }
        return size
    }

    func updateNSView(_ view: SurfaceView, context: Context) {
        view.paint = paint
        view.needsDisplay = true
    }

    final class SurfaceView: NSView {
        var paint: Paint?
        override var isFlipped: Bool { true }
        override var isOpaque: Bool { false }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidChangeBackingProperties() {
            super.viewDidChangeBackingProperties()
            needsDisplay = true
        }

        override func draw(_ dirtyRect: NSRect) {
            guard !bounds.isEmpty, let cg = NSGraphicsContext.current?.cgContext else { return }
            cg.saveGState()
            defer { cg.restoreGState() }
            cg.clip(to: bounds)
            cg.setShouldAntialias(true)
            var painter = SkinPainter(context: cg)
            paint?(&painter, bounds.size)
        }
    }
}

/// Transforms have value semantics. A rotated copy of a painter never affects
/// a sibling drawing in the same Quartz context.
@MainActor
struct SkinPainter {
    enum Shade {
        case color(Color)
        case radialGradient(Gradient, center: CGPoint, startRadius: CGFloat, endRadius: CGFloat)
    }

    private let cg: CGContext
    private var transform = CGAffineTransform.identity

    init(context: CGContext) { cg = context }

    mutating func translateBy(x: CGFloat, y: CGFloat) {
        transform = transform.translatedBy(x: x, y: y)
    }

    mutating func scaleBy(x: CGFloat, y: CGFloat) {
        transform = transform.scaledBy(x: x, y: y)
    }

    mutating func rotate(by angle: Angle) {
        transform = transform.rotated(by: CGFloat(angle.radians))
    }

    func draw(_ image: CGImage, in rect: CGRect, interpolation: CGInterpolationQuality = .high) {
        cg.saveGState()
        defer { cg.restoreGState() }
        cg.concatenate(transform)
        cg.interpolationQuality = interpolation
        cg.translateBy(x: rect.minX, y: rect.maxY)
        cg.scaleBy(x: 1, y: -1)
        cg.draw(image, in: CGRect(origin: .zero, size: rect.size))
    }

    func fill(_ path: Path, with shade: Shade) {
        paint(path, shade, strokeWidth: nil)
    }

    func stroke(_ path: Path, with shade: Shade, lineWidth: CGFloat = 1) {
        paint(path, shade, strokeWidth: lineWidth)
    }

    private func paint(_ path: Path, _ shade: Shade, strokeWidth: CGFloat?) {
        cg.saveGState()
        defer { cg.restoreGState() }
        cg.concatenate(transform)
        cg.beginPath()
        cg.addPath(path.cgPath)
        if let strokeWidth { cg.setLineWidth(strokeWidth) }
        switch shade {
        case .color(let tint):
            let color = NSColor(tint).cgColor
            if strokeWidth != nil {
                cg.setStrokeColor(color)
                cg.strokePath()
            } else {
                cg.setFillColor(color)
                cg.fillPath()
            }
        case let .radialGradient(ramp, center, start, end):
            if strokeWidth != nil { cg.replacePathWithStrokedPath() }
            cg.clip()
            let colors = ramp.stops.map { NSColor($0.color).cgColor }
            let stops = ramp.stops.map { CGFloat($0.location) }
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                            colors: colors as CFArray, locations: stops) else { return }
            cg.drawRadialGradient(gradient, startCenter: center, startRadius: start,
                                  endCenter: center, endRadius: end,
                                  options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
    }
}
