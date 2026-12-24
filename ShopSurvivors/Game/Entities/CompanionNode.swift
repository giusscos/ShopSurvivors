import SpriteKit

final class CompanionNode: SKSpriteNode {
    var browseTarget: CGPoint?
    var browsePause: TimeInterval = 0
    var facingDX: CGFloat = 1
    /// Seconds without meaningful progress toward the current browse target.
    var stuckTimer: TimeInterval = 0
    var lastProgressDist: CGFloat = .greatestFiniteMagnitude
    var chatCooldown: TimeInterval = 0
    let walk = WalkAnimator(baseName: "companion")
    let browseSpeed: CGFloat = 55

    static var shoppingLines: [String] {
        [
            String(localized: "I need one more of these!"),
            String(localized: "This is so cool!"),
            String(localized: "Wow, 50% off!"),
            String(localized: "Do we already have this?"),
            String(localized: "Ooh, impulse buy!"),
            String(localized: "It's practically free!"),
            String(localized: "My cart needs this."),
            String(localized: "Look at that clearance!"),
            String(localized: "Two is better than one!"),
            String(localized: "This matches everything!"),
            String(localized: "Treat yourself!"),
            String(localized: "Budget? What budget?"),
        ]
    }

    init() {
        super.init(texture: Sprites.texture("companion_idle"), color: .clear, size: CGSize(width: 36, height: 49.5))
        name = "companion"
        anchorPoint = CGPoint(x: 0.5, y: 0.36)
        addChild(Sprites.shadow(width: 32, y: -16))
        addChild(ActorTag.make(String(localized: "FRIEND", comment: "Tag above the friend's character. Keep short."), color: UIColor(red: 1.0, green: 0.74, blue: 0.42, alpha: 1)))
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
