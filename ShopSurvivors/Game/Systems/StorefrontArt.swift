import SpriteKit
import SwiftUI
import UIKit

/// Paints a whole storefront into one texture: one node per store instead of ~60 shapes.
@MainActor
enum StorefrontArt {
    static let size = CGSize(width: 262, height: 226)
    static let doorWidth: CGFloat = 52

    static func texture(for store: StoreLevel, locked: Bool, detail: String) -> SKTexture {
        let accent = UIColor(store.accentColor)
        let wall = UIColor(store.wallColor)
        let ink = FXTextures.ink
        let w = size.width, h = size.height

        let image = UIGraphicsImageRenderer(size: size).image { context in
            let ctx = context.cgContext
            ctx.interpolationQuality = .none

            func fill(_ rect: CGRect, _ color: UIColor) {
                color.setFill()
                ctx.fill(rect)
            }
            func box(_ rect: CGRect, _ color: UIColor, border: CGFloat = 3) {
                fill(rect.insetBy(dx: -border, dy: -border), ink)
                fill(rect, color)
            }
            func text(_ string: String, in rect: CGRect, size: CGFloat, color: UIColor) {
                var fontSize = size
                var attributes: [NSAttributedString.Key: Any] = [:]
                var measured = CGSize.zero
                // Shrink long translations to fit the sign.
                repeat {
                    attributes = [.font: FXTextures.font(fontSize, weight: .black), .foregroundColor: color]
                    measured = (string as NSString).size(withAttributes: attributes)
                    fontSize -= 0.5
                } while measured.width > rect.width && fontSize > 7
                (string as NSString).draw(
                    at: CGPoint(x: rect.midX - measured.width / 2, y: rect.midY - measured.height / 2),
                    withAttributes: attributes
                )
            }

            // Facade
            box(CGRect(x: 14, y: 36, width: w - 28, height: h - 39), wall)
            fill(CGRect(x: 14, y: h - 17, width: w - 28, height: 14), accent)
            fill(CGRect(x: 14, y: h - 17, width: w - 28, height: 3), UIColor.white.withAlphaComponent(0.35))

            // Sign
            box(CGRect(x: 8, y: 6, width: w - 16, height: 40), ink, border: 0)
            fill(CGRect(x: 11, y: 9, width: w - 22, height: 34), accent)
            fill(CGRect(x: 11, y: 9, width: w - 22, height: 4), UIColor.white.withAlphaComponent(0.35))
            text(store.name.localizedUppercase, in: CGRect(x: 18, y: 12, width: w - 36, height: 31), size: 17, color: ink)

            // Striped awning with scalloped edge
            let stripes = 12
            let stripeW = (w - 20) / CGFloat(stripes)
            fill(CGRect(x: 7, y: 46, width: w - 14, height: 28), ink)
            for i in 0..<stripes {
                let color = i % 2 == 0 ? accent : UIColor(red: 1, green: 0.97, blue: 0.9, alpha: 1)
                let x = 10 + CGFloat(i) * stripeW
                let scallop = CGRect(x: x, y: 66, width: stripeW, height: 18)
                ink.setFill()
                ctx.fillEllipse(in: scallop.insetBy(dx: -1.5, dy: -2.5))
                fill(CGRect(x: x, y: 49, width: stripeW, height: 26), color)
                color.setFill()
                ctx.fillEllipse(in: scallop)
            }

            // Windows with this store's own shelves inside
            let fixture = UIImage(named: "prop_\(store.baseId)")
            for x in [26, w - 26 - 70] {
                let pane = CGRect(x: x, y: 104, width: 70, height: 72)
                box(pane, UIColor(red: 0.98, green: 0.93, blue: 0.78, alpha: 1), border: 4)
                fixture?.draw(in: CGRect(x: pane.minX + 3, y: pane.minY + 15, width: 64, height: 54.4))
                let shine = UIBezierPath()
                shine.move(to: CGPoint(x: pane.minX + 8, y: pane.maxY))
                shine.addLine(to: CGPoint(x: pane.minX + 34, y: pane.minY))
                shine.addLine(to: CGPoint(x: pane.minX + 48, y: pane.minY))
                shine.addLine(to: CGPoint(x: pane.minX + 22, y: pane.maxY))
                shine.close()
                UIColor.white.withAlphaComponent(0.22).setFill()
                shine.fill()
            }

            // Door
            let door = CGRect(x: w / 2 - doorWidth / 2, y: 112, width: doorWidth, height: h - 115)
            box(door, locked ? UIColor(white: 0.36, alpha: 1) : UIColor(red: 1, green: 0.88, blue: 0.56, alpha: 1), border: 4)
            if locked {
                for y in stride(from: door.minY + 6, to: door.maxY, by: 9) {
                    fill(CGRect(x: door.minX, y: y, width: door.width, height: 2), UIColor(white: 0.24, alpha: 1))
                }
                UIImage(systemName: "lock.fill")?
                    .withTintColor(UIColor(red: 1, green: 0.82, blue: 0.35, alpha: 1))
                    .draw(in: CGRect(x: door.midX - 13, y: door.midY - 20, width: 26, height: 34))
            } else {
                fill(CGRect(x: door.midX - 1.5, y: door.minY, width: 3, height: door.height), ink)
                fill(CGRect(x: door.midX - 8, y: door.midY, width: 4, height: 14), ink)
                fill(CGRect(x: door.midX + 4, y: door.midY, width: 4, height: 14), ink)
            }

            if locked {
                UIColor(red: 0.1, green: 0.1, blue: 0.16, alpha: 0.38).setFill()
                ctx.fill(CGRect(x: 11, y: 46, width: w - 22, height: h - 46), blendMode: .sourceAtop)
            }

            // Status plate above the door
            let plate = CGRect(x: w / 2 - 74, y: 86, width: 148, height: 19)
            UIColor(red: 0.08, green: 0.1, blue: 0.14, alpha: 0.92).setFill()
            UIBezierPath(roundedRect: plate, cornerRadius: 6).fill()
            text(detail, in: plate.insetBy(dx: 6, dy: 0), size: 12,
                 color: locked ? UIColor(white: 0.85, alpha: 1) : UIColor(red: 1, green: 0.85, blue: 0.4, alpha: 1))
        }
        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        return texture
    }
}

private extension CGContext {
    func fill(_ rect: CGRect, blendMode: CGBlendMode) {
        saveGState()
        setBlendMode(blendMode)
        fill(rect)
        restoreGState()
    }
}
