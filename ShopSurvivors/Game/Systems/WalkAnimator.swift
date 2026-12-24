import SpriteKit

/// 3-frame walk cycle using `name_idle`, `name_walk1`, `name_walk2`.
final class WalkAnimator {
    /// Children with this name keep facing the player when the sprite flips.
    static let tagName = "tag"
    private static var textureCache: [String: [SKTexture]] = [:]

    private let textures: [SKTexture]
    private var frameIndex = 0
    private var timer: TimeInterval = 0
    private let frameDuration: TimeInterval = 0.18
    private var lastFacingSign: CGFloat = 0

    init(baseName: String) {
        if let cached = Self.textureCache[baseName] {
            textures = cached
            return
        }

        let loaded = ["idle", "walk1", "walk2"].map { Sprites.texture("\(baseName)_\($0)") }
        Self.textureCache[baseName] = loaded
        textures = loaded
    }

    /// Call when a pooled sprite's scale and texture are reset from outside.
    func reset() {
        frameIndex = 0
        timer = 0
        lastFacingSign = 0
    }

    func update(sprite: SKSpriteNode, moving: Bool, facingDX: CGFloat, dt: TimeInterval) {
        let facingSign: CGFloat
        if facingDX < -0.15 {
            facingSign = -1
        } else if facingDX > 0.15 {
            facingSign = 1
        } else {
            facingSign = lastFacingSign == 0 ? 1 : lastFacingSign
        }

        if facingSign != lastFacingSign {
            lastFacingSign = facingSign
            sprite.xScale = facingSign
            // Counter-flip text so it never reads mirrored.
            for child in sprite.children where child.name == Self.tagName {
                child.xScale = facingSign
            }
        }

        guard moving else {
            if frameIndex != 0 {
                frameIndex = 0
                sprite.texture = textures[0]
            }
            timer = 0
            return
        }

        timer += dt
        if timer >= frameDuration {
            timer -= frameDuration
            let next = frameIndex == 1 ? 2 : 1
            if next != frameIndex {
                frameIndex = next
                sprite.texture = textures[frameIndex]
            }
        }
    }
}
