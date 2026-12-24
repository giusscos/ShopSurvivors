import SpriteKit

final class PlayerNode: SKSpriteNode {
    var facing: CGVector = CGVector(dx: 1, dy: 0)
    var baseSpeed: CGFloat = 160
    let walk = WalkAnimator(baseName: "player")

    init() {
        super.init(texture: Sprites.texture("player_idle"), color: .clear, size: CGSize(width: 37, height: 50.9))
        name = "player"
        anchorPoint = CGPoint(x: 0.5, y: 0.36)
        addChild(Sprites.shadow(width: 32, y: -16))
        addChild(ActorTag.make(String(localized: "YOU", comment: "Tag above the player's character. Keep very short."), color: UIColor(red: 0.45, green: 0.95, blue: 0.85, alpha: 1)))
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

/// Name tag floating over the player and friend.
@MainActor
enum ActorTag {
    static func make(_ text: String, color: UIColor) -> SKSpriteNode {
        let tag = SKSpriteNode(texture: FXTextures.floating(text, color: color, size: 10))
        tag.name = WalkAnimator.tagName
        tag.position = CGPoint(x: 0, y: 40)
        // Same layer as other text, whatever the actor's depth.
        tag.zPosition = Layer.text - 100
        return tag
    }
}
