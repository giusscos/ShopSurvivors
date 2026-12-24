import SpriteKit

/// XP gem. Pooled by `GameScene`.
final class XPOrbNode: SKSpriteNode {
    private(set) var amount = 0
    /// Seconds until the gem despawns if not collected.
    var life: TimeInterval = 0

    init() {
        super.init(texture: Sprites.texture("xp_orb"), color: .clear, size: CGSize(width: 20, height: 20))
        name = "xpOrb"
        zPosition = Layer.pickup
    }

    func drop(amount: Int, at point: CGPoint) {
        self.amount = amount
        life = 6.0
        alpha = 1
        position = point
        // Bigger gems for tougher clerks, instead of a text label on every gem.
        let side: CGFloat = amount >= 5 ? 26 : (amount >= 3 ? 21 : 17)
        size = CGSize(width: side, height: side)
        removeAllActions()
        setScale(0.4)
        run(.sequence([.scale(to: 1.25, duration: 0.09), .scale(to: 1, duration: 0.08)]))
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
