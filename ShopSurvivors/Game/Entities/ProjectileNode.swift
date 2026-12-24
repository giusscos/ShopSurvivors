import SpriteKit

/// A thrown receipt. Pooled by `GameScene`.
final class ProjectileNode: SKSpriteNode {
    private(set) var damage: CGFloat = 0
    var life: TimeInterval = 0
    var pierceLeft = 0
    /// Manual velocity (no physics body).
    var velocity: CGVector = .zero

    init() {
        super.init(texture: Sprites.texture("proj_receipt"), color: .clear, size: CGSize(width: 24, height: 24))
        name = "projectile"
        zPosition = Layer.effects
    }

    func launch(from origin: CGPoint, velocity: CGVector, damage: CGFloat) {
        position = origin
        self.velocity = velocity
        self.damage = damage
        life = 1.0
        pierceLeft = 1
        zRotation = 0
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
