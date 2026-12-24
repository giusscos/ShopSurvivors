import SpriteKit

final class CouponNode: SKSpriteNode {
    var life: TimeInterval = 4.5
    let lureRadius: CGFloat = 140

    init() {
        super.init(texture: Sprites.texture("coupon"), color: .clear, size: CGSize(width: 42, height: 31.5))
        name = "coupon"
        zPosition = Layer.pickup

        let ring = SKSpriteNode(texture: FXTextures.lureRing, size: CGSize(width: lureRadius * 2, height: lureRadius * 2))
        ring.zPosition = Layer.ground - Layer.pickup
        ring.run(.repeatForever(.rotate(byAngle: .pi * 2, duration: 14)))
        addChild(ring)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
