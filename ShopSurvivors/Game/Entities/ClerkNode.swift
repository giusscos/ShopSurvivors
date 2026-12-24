import SpriteKit

final class ClerkNode: SKSpriteNode {
    static let spriteSize = CGSize(width: 34, height: 46.75)

    let clerkType: ClerkType
    var hp: CGFloat
    var pitchCooldown: TimeInterval = 0
    var lureTarget: CGPoint?
    var lureTimeRemaining: TimeInterval = 0
    var knockbackVelocity: CGVector = .zero
    var facingDX: CGFloat = 1
    /// Set by soft-separation when another clerk is within pack range.
    var hasPackNeighbor = false
    let walk: WalkAnimator

    init(type: ClerkType) {
        self.clerkType = type
        self.hp = type.maxHP
        self.walk = WalkAnimator(baseName: type.spriteName)
        super.init(texture: Sprites.texture("\(type.spriteName)_idle"), color: .clear, size: Self.spriteSize)
        name = "clerk"
        // Position is the lower body, so collision circles line up with the feet.
        anchorPoint = CGPoint(x: 0.5, y: 0.36)
        addChild(Sprites.shadow(width: 28, y: -15))
        // No physics body — movement and separation are manual (avoids clerk pile-up solver cost).
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func applyDamage(_ amount: CGFloat, knockback: CGVector, flash: Bool) {
        hp -= amount
        knockbackVelocity = knockback
        guard flash else { return }
        // Instant tint; GameScene decays colorBlendFactor (no SKAction churn).
        color = .white
        colorBlendFactor = 0.75
    }

    func prepareForReuse() {
        removeAllActions()
        alpha = 1
        zRotation = 0
        setScale(1)
        colorBlendFactor = 0
        color = .clear
        knockbackVelocity = .zero
        lureTarget = nil
        lureTimeRemaining = 0
        pitchCooldown = 0
        hasPackNeighbor = false
        facingDX = 1
        hp = clerkType.maxHP
        texture = Sprites.texture("\(clerkType.spriteName)_idle")
        walk.reset()
    }
}
