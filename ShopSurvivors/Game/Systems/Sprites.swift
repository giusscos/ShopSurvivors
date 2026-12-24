import SpriteKit

/// Shared, nearest-filtered textures from the `Sprites` atlas.
@MainActor
enum Sprites {
    private static var cache: [String: SKTexture] = [:]

    static func texture(_ name: String) -> SKTexture {
        if let hit = cache[name] { return hit }
        let texture = SKTexture(imageNamed: name)
        texture.filteringMode = .nearest
        cache[name] = texture
        return texture
    }

    /// Uploads the atlas before the first frame so new clerk types don't hitch mid-run.
    static func preload() {
        SKTextureAtlas(named: "Sprites").preload {}
    }

    /// Soft ground shadow. Sits far below the parent so every shadow shares one layer.
    static func shadow(width: CGFloat, y: CGFloat) -> SKSpriteNode {
        let node = SKSpriteNode(texture: FXTextures.shadow, size: CGSize(width: width, height: width * 0.42))
        node.position = CGPoint(x: 0, y: y)
        node.zPosition = Layer.shadowOffset
        return node
    }

    /// Repeating floor. One tile map draws the arena without a full-size bitmap in memory.
    static func floor(named name: String, covering size: CGSize) -> SKTileMapNode {
        let tile = CGSize(width: 128, height: 128)
        let texture = SKTexture(imageNamed: name)
        texture.filteringMode = .nearest
        let group = SKTileGroup(tileDefinition: SKTileDefinition(texture: texture, size: tile))
        let map = SKTileMapNode(
            tileSet: SKTileSet(tileGroups: [group]),
            columns: Int((size.width / tile.width).rounded(.up)),
            rows: Int((size.height / tile.height).rounded(.up)),
            tileSize: tile,
            fillWith: group
        )
        map.zPosition = Layer.floor
        return map
    }
}

/// Z ordering. Anything standing on the floor is sorted by its feet.
nonisolated enum Layer {
    static let floor: CGFloat = -300
    static let wall: CGFloat = -200
    /// Relative to a standing node (z ≈ 60…140), which puts shadows around -100…-20.
    static let shadowOffset: CGFloat = -160
    static let ground: CGFloat = 20
    static let pickup: CGFloat = 40
    static let effects: CGFloat = 160
    static let text: CGFloat = 200
    static let overlay: CGFloat = 400

    static func standing(feetY: CGFloat) -> CGFloat {
        100 - (feetY * 0.25).rounded() * 0.2
    }
}
