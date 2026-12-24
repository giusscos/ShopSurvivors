import SpriteKit
import UIKit

/// Effect textures drawn once and reused — no live `SKShapeNode` tessellation or label rasterising
/// during play.
@MainActor
enum FXTextures {
    /// Soft-edged white disc for pulses, glows and puffs.
    static let softCircle = draw(CGSize(width: 96, height: 96)) { ctx, size in
        radial(ctx, size, [(0, 0.75), (0.7, 0.55), (0.88, 0.9), (0.94, 0.9), (1, 0)])
    }

    static let shadow = draw(CGSize(width: 48, height: 20)) { ctx, size in
        UIColor.black.withAlphaComponent(0.28).setFill()
        ctx.fillEllipse(in: CGRect(origin: .zero, size: size))
    }

    /// Price Aura: faint fill with a crisp double rim.
    static let auraRing = draw(CGSize(width: 192, height: 192)) { ctx, size in
        let rect = CGRect(origin: .zero, size: size)
        UIColor.white.withAlphaComponent(0.2).setFill()
        ctx.fillEllipse(in: rect.insetBy(dx: 5, dy: 5))
        UIColor.white.setStroke()
        ctx.setLineWidth(5)
        ctx.strokeEllipse(in: rect.insetBy(dx: 5, dy: 5))
        ctx.setLineWidth(2.5)
        ctx.setLineDash(phase: 0, lengths: [12, 10])
        ctx.strokeEllipse(in: rect.insetBy(dx: 16, dy: 16))
    }

    static let lureRing = draw(CGSize(width: 280, height: 280)) { ctx, size in
        let rect = CGRect(origin: .zero, size: size).insetBy(dx: 4, dy: 4)
        UIColor(red: 1, green: 0.6, blue: 0.15, alpha: 0.16).setFill()
        ctx.fillEllipse(in: rect)
        UIColor(red: 1, green: 0.5, blue: 0.1, alpha: 0.85).setStroke()
        ctx.setLineWidth(4)
        ctx.setLineDash(phase: 0, lengths: [16, 12])
        ctx.strokeEllipse(in: rect)
    }

    /// Scan fan (apex at left-center) for barcode laser cones.
    static let softWedge = draw(CGSize(width: 128, height: 128)) { ctx, size in
        let apex = CGPoint(x: 2, y: size.height * 0.5)
        // The texture is stretched to (range, farWidth), which widens this to the weapon's angle.
        let halfAngle: CGFloat = 0.44
        for i in 0..<9 {
            let a = -halfAngle + halfAngle * 2 * CGFloat(i) / 8
            let path = UIBezierPath()
            path.move(to: apex)
            path.addLine(to: CGPoint(x: apex.x + cos(a) * 120, y: apex.y + sin(a) * 120))
            path.lineWidth = i % 2 == 0 ? 5 : 2
            UIColor.white.withAlphaComponent(i % 2 == 0 ? 0.55 : 0.8).setStroke()
            path.stroke()
        }
        let rim = UIBezierPath(arcCenter: apex, radius: 118, startAngle: -halfAngle, endAngle: halfAngle, clockwise: true)
        rim.lineWidth = 6
        UIColor.white.setStroke()
        rim.stroke()
    }

    /// Right-pointing chevron for the off-screen friend marker.
    static let arrow = draw(CGSize(width: 22, height: 26)) { _, size in
        let path = UIBezierPath()
        path.move(to: CGPoint(x: 3, y: 3))
        path.addLine(to: CGPoint(x: size.width - 3, y: size.height / 2))
        path.addLine(to: CGPoint(x: 3, y: size.height - 3))
        path.close()
        path.lineJoinStyle = .round
        path.lineWidth = 4
        ink.setStroke()
        path.stroke()
        UIColor.white.setFill()
        path.fill()
    }

    // MARK: - Text

    nonisolated static let ink = UIColor(red: 0.15, green: 0.11, blue: 0.16, alpha: 1)

    private static var textCache: [String: SKTexture] = [:]
    private static let textCacheLimit = 160

    /// Outlined floating text (damage, XP, "-$5").
    static func floating(_ text: String, color: UIColor, size: CGFloat) -> SKTexture {
        cached("f|\(text)|\(color.hash)|\(size)") {
            let base: [NSAttributedString.Key: Any] = [.font: font(size)]
            let bounds = (text as NSString).size(withAttributes: base)
            return draw(CGSize(width: ceil(bounds.width) + 6, height: ceil(bounds.height) + 4)) { _, _ in
                let at = CGPoint(x: 3, y: 2)
                // Stroke first, then fill on top, so the outline never eats into the glyphs.
                var stroke = base
                stroke[.strokeColor] = ink
                stroke[.strokeWidth] = 28
                (text as NSString).draw(at: at, withAttributes: stroke)
                var fill = base
                fill[.foregroundColor] = color
                (text as NSString).draw(at: at, withAttributes: fill)
            }
        }
    }

    /// Speech bubble with a tail at the bottom center.
    static func bubble(_ text: String, fill: UIColor, textColor: UIColor) -> SKTexture {
        cached("b|\(text)|\(fill.hash)") {
            let attributes: [NSAttributedString.Key: Any] = [.font: font(11), .foregroundColor: textColor]
            let bounds = (text as NSString).size(withAttributes: attributes)
            let body = CGSize(width: ceil(bounds.width) + 16, height: ceil(bounds.height) + 8)
            return draw(CGSize(width: body.width + 4, height: body.height + 10)) { _, size in
                let rect = CGRect(x: 2, y: 2, width: body.width, height: body.height)
                let shape = UIBezierPath(roundedRect: rect, cornerRadius: 7)
                let tail = UIBezierPath()
                tail.move(to: CGPoint(x: size.width / 2 - 5, y: rect.maxY - 1))
                tail.addLine(to: CGPoint(x: size.width / 2, y: rect.maxY + 6))
                tail.addLine(to: CGPoint(x: size.width / 2 + 5, y: rect.maxY - 1))
                ink.setStroke()
                shape.lineWidth = 2.5
                tail.lineWidth = 2.5
                shape.stroke()
                tail.stroke()
                fill.setFill()
                shape.fill()
                tail.fill()
                (text as NSString).draw(at: CGPoint(x: rect.minX + 8, y: rect.minY + 4), withAttributes: attributes)
            }
        }
    }

    nonisolated static func font(_ size: CGFloat, weight: UIFont.Weight = .heavy) -> UIFont {
        let system = UIFont.systemFont(ofSize: size, weight: weight)
        guard let rounded = system.fontDescriptor.withDesign(.rounded) else { return system }
        return UIFont(descriptor: rounded, size: size)
    }

    private static func cached(_ key: String, make: () -> SKTexture) -> SKTexture {
        if let hit = textCache[key] { return hit }
        if textCache.count >= textCacheLimit { textCache.removeAll(keepingCapacity: true) }
        let texture = make()
        textCache[key] = texture
        return texture
    }

    // MARK: - Drawing

    private static func draw(_ size: CGSize, _ body: (CGContext, CGSize) -> Void) -> SKTexture {
        let image = UIGraphicsImageRenderer(size: size).image { body($0.cgContext, size) }
        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        return texture
    }

    private static func radial(_ ctx: CGContext, _ size: CGSize, _ stops: [(CGFloat, CGFloat)]) {
        let colors = stops.map { UIColor.white.withAlphaComponent($0.1).cgColor } as CFArray
        guard let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: stops.map(\.0)
        ) else { return }
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        ctx.drawRadialGradient(
            gradient, startCenter: center, startRadius: 0,
            endCenter: center, endRadius: size.width / 2, options: []
        )
    }
}
