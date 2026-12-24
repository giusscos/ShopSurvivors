import GameController
import SpriteKit
import SwiftUI

@MainActor
final class StoreHubScene: SKScene {
    private weak var session: GameSession?
    private var player: PlayerNode!
    private var companion: CompanionNode!
    private var worldNode = SKNode()
    private var cameraNode = SKCameraNode()
    private var doorZones: [(store: StoreLevel, index: Int, rect: CGRect, locked: Bool)] = []
    private var enterCooldown: TimeInterval = 0
    /// Keeps a tapped store's "locked" message up instead of clearing it next frame.
    private var hintHold: TimeInterval = 0
    private var lastUpdateTime: TimeInterval = 0
    private var wasDifficultyPending = false
    private let arenaSize = CGSize(width: 1200, height: 700)
    private var wallBoundaryY: CGFloat = 0

    func configure(session: GameSession) {
        self.session = session
    }

    override func didMove(to view: SKView) {
        backgroundColor = UIColor(red: 0.12, green: 0.42, blue: 0.46, alpha: 1)
        view.preferredFramesPerSecond = UIScreen.main.maximumFramesPerSecond
        view.ignoresSiblingOrder = true
        Sprites.preload()
        physicsWorld.gravity = .zero
        isUserInteractionEnabled = true

        removeAllChildren()
        doorZones.removeAll()
        lastUpdateTime = 0

        addChild(worldNode)
        buildCorridor()
        spawnCharacters()

        camera = cameraNode
        addChild(cameraNode)
        cameraNode.position = player.position

        fitCamera()
        snapCamera()
        updateHint(for: nil)
    }

    /// World height of the line where storefronts meet the floor.
    private let facadeBaseY: CGFloat = 30
    /// World height shown at the top edge of the screen, leaving room for the buttons.
    private let visibleTopY: CGFloat = 306

    private func buildCorridor() {
        worldNode.addChild(Sprites.floor(named: "floor_hub", covering: CGSize(width: arenaSize.width + 512, height: arenaSize.height + 512)))

        // Back wall
        let wall = SKSpriteNode(
            color: UIColor(red: 0.12, green: 0.42, blue: 0.46, alpha: 1),
            size: CGSize(width: arenaSize.width + 800, height: 800)
        )
        wall.anchorPoint = CGPoint(x: 0.5, y: 0)
        wall.position = CGPoint(x: 0, y: facadeBaseY)
        wall.zPosition = Layer.wall
        worldNode.addChild(wall)
        let skirting = SKSpriteNode(
            color: UIColor(red: 0.07, green: 0.27, blue: 0.31, alpha: 1),
            size: CGSize(width: arenaSize.width + 800, height: 14)
        )
        skirting.anchorPoint = CGPoint(x: 0.5, y: 0)
        skirting.position = wall.position
        skirting.zPosition = Layer.wall + 1
        worldNode.addChild(skirting)
        let contact = SKSpriteNode(
            color: UIColor.black.withAlphaComponent(0.14),
            size: CGSize(width: arenaSize.width + 800, height: 10)
        )
        contact.anchorPoint = CGPoint(x: 0.5, y: 1)
        contact.position = wall.position
        contact.zPosition = Layer.wall + 1
        worldNode.addChild(contact)

        // Feet sit 16 pt below the position, so this stops players right at the doors.
        wallBoundaryY = facadeBaseY + 14

        let stores = StoreLevel.hubStores(mallCleared: session?.mallCleared ?? false)
        let spacing: CGFloat = 296
        let startX = -spacing * CGFloat(stores.count - 1) / 2
        var newest: CGFloat?
        for (index, store) in stores.enumerated() {
            let locked = store.isEndless
                ? !(session?.mallCleared ?? false)
                : index > (session?.unlockedStoreIndex ?? 0)
            let x = startX + CGFloat(index) * spacing
            buildStorefront(store: store, index: index, x: x, locked: locked)
            if !locked { newest = x }
        }
        for i in 0...stores.count {
            let plant = SKSpriteNode(texture: Sprites.texture("prop_plant"), size: CGSize(width: 40, height: 56.7))
            plant.anchorPoint = CGPoint(x: 0.5, y: 0)
            plant.position = CGPoint(x: startX - spacing / 2 + CGFloat(i) * spacing, y: facadeBaseY - 8)
            plant.zPosition = Layer.wall + 4
            worldNode.addChild(plant)
        }
        // Point at the furthest store the player can enter.
        if let newest { addDoorArrow(x: newest) }
    }

    private func addDoorArrow(x: CGFloat) {
        let arrow = SKSpriteNode(texture: FXTextures.arrow)
        arrow.color = UIColor(red: 1, green: 0.55, blue: 0.25, alpha: 1)
        arrow.colorBlendFactor = 1
        arrow.zRotation = .pi / 2
        arrow.setScale(1.3)
        arrow.position = CGPoint(x: x, y: facadeBaseY - 30)
        arrow.zPosition = Layer.ground
        worldNode.addChild(arrow)
        guard session?.reducedFX != true else { return }
        let bob = SKAction.sequence([.moveBy(x: 0, y: 8, duration: 0.4), .moveBy(x: 0, y: -8, duration: 0.4)])
        bob.timingMode = .easeInEaseOut
        arrow.run(.repeatForever(bob))
    }

    private func buildStorefront(store: StoreLevel, index: Int, x: CGFloat, locked: Bool) {
        let detail: String
        if locked {
            detail = String(localized: "LOCKED", comment: "Shown on a store that is not open yet")
        } else if let best = session?.formattedBest(for: store) {
            detail = best
        } else {
            detail = store.isEndless
                ? String(localized: "ENDLESS", comment: "Shown on the store with no time limit")
                : String(localized: "OPEN", comment: "Shown on a store the player can enter")
        }
        let front = SKSpriteNode(texture: StorefrontArt.texture(for: store, locked: locked, detail: detail), size: StorefrontArt.size)
        front.anchorPoint = CGPoint(x: 0.5, y: 0)
        front.position = CGPoint(x: x, y: facadeBaseY)
        front.zPosition = Layer.wall + 2
        front.name = "storefront_\(store.id)"
        front.userData = ["storeId": store.id, "locked": locked]
        worldNode.addChild(front)

        let zone = CGRect(x: x - 36, y: facadeBaseY - 6, width: 72, height: 70)
        doorZones.append((store: store, index: index, rect: zone, locked: locked))
    }

    private func spawnCharacters() {
        player = PlayerNode()
        player.position = CGPoint(x: 0, y: -4)
        worldNode.addChild(player)

        companion = CompanionNode()
        companion.position = CGPoint(x: -50, y: -12)
        worldNode.addChild(companion)
    }

    override func update(_ currentTime: TimeInterval) {
        guard let session else { return }

        let difficultyPending = session.pendingStoreForDifficulty != nil
        if wasDifficultyPending, !difficultyPending {
            // Picker just closed — stop re-triggering while still standing in the door.
            enterCooldown = 1.5
            nudgeOutOfDoorIfNeeded()
            session.moveVector = .zero
        }
        wasDifficultyPending = difficultyPending

        if difficultyPending {
            session.moveVector = .zero
            let rawDt: TimeInterval
            if lastUpdateTime == 0 {
                rawDt = 1.0 / 60.0
            } else {
                rawDt = currentTime - lastUpdateTime
            }
            lastUpdateTime = currentTime
            let dt = min(max(rawDt, 0), 1.0 / 20.0)
            updatePlayer(dt: dt, session: session)
            updateCompanion(dt: dt)
            updateCamera(dt: dt)
            return
        }

        if GameControllerManager.shared.isConnected {
            GameControllerManager.shared.pollMovement(into: session)
        }
        if GCKeyboard.coalesced != nil {
            GameControllerManager.shared.pollKeyboard(into: session)
        }
        let rawDt: TimeInterval
        if lastUpdateTime == 0 {
            rawDt = 1.0 / 60.0
        } else {
            rawDt = currentTime - lastUpdateTime
        }
        lastUpdateTime = currentTime
        let dt = min(max(rawDt, 0), 1.0 / 20.0)
        enterCooldown = max(0, enterCooldown - dt)
        hintHold = max(0, hintHold - dt)

        updatePlayer(dt: dt, session: session)
        updateCompanion(dt: dt)
        updateCamera(dt: dt)
        checkDoorEntry(session: session)
    }

    private func nudgeOutOfDoorIfNeeded() {
        for zone in doorZones where !zone.locked && zone.rect.contains(player.position) {
            player.position.y = min(player.position.y, zone.rect.minY - 16)
            break
        }
    }

    private func updatePlayer(dt: TimeInterval, session: GameSession) {
        let input = session.moveVector
        let len = hypot(input.dx, input.dy)
        let moving = len > 0.05
        if moving {
            let speed = player.baseSpeed * 1.05
            player.position.x += input.dx / len * speed * CGFloat(dt)
            player.position.y += input.dy / len * speed * CGFloat(dt)
            player.facing = CGVector(dx: input.dx / len, dy: input.dy / len)
        }
        clampToArena(player)
        player.walk.update(sprite: player, moving: moving, facingDX: player.facing.dx, dt: dt)
    }

    private func updateCompanion(dt: TimeInterval) {
        let target = CGPoint(x: player.position.x - 42, y: player.position.y - 10)
        let dx = target.x - companion.position.x
        let dy = target.y - companion.position.y
        let dist = hypot(dx, dy)
        var moving = false
        if dist > 18 {
            let speed: CGFloat = 140
            companion.position.x += dx / dist * speed * CGFloat(dt)
            companion.position.y += dy / dist * speed * CGFloat(dt)
            companion.facingDX = dx
            moving = true
        }
        clampToArena(companion)
        companion.walk.update(sprite: companion, moving: moving, facingDX: companion.facingDX, dt: dt)
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        fitCamera()
    }

    private func fitCamera() {
        guard size.height > 0 else { return }
        cameraNode.setScale(min(1, 540 / size.height))
    }

    /// Storefronts stay framed at the top of the screen; the camera only pans sideways.
    private var cameraTarget: CGPoint {
        let halfW = size.width / 2 * cameraNode.xScale
        let halfH = size.height / 2 * cameraNode.yScale
        let limit = max(0, arenaSize.width / 2 - halfW)
        return CGPoint(x: min(max(player.position.x, -limit), limit), y: visibleTopY - halfH)
    }

    private func snapCamera() {
        cameraNode.position = cameraTarget
    }

    private func updateCamera(dt: TimeInterval) {
        let blend = 1 - CGFloat(pow(0.86, dt * 60))
        let target = cameraTarget
        cameraNode.position.x += (target.x - cameraNode.position.x) * blend
        cameraNode.position.y = target.y
        player.zPosition = Layer.standing(feetY: player.position.y - 16)
        companion.zPosition = Layer.standing(feetY: companion.position.y - 16)
    }

    private func checkDoorEntry(session: GameSession) {
        for zone in doorZones {
            if zone.rect.contains(player.position) {
                updateHint(for: zone)
                if !zone.locked, enterCooldown <= 0 {
                    enterStore(zone.store)
                }
                return
            }
        }
        if hintHold <= 0 { updateHint(for: nil) }
    }

    private func updateHint(for zone: (store: StoreLevel, index: Int, rect: CGRect, locked: Bool)?) {
        let hint: String
        if let zone, zone.locked {
            hint = zone.store.isEndless
                ? String(localized: "Clear all three stores to unlock an endless run.")
                : String(localized: "Locked. Clear the previous store first.")
        } else {
            hint = String(localized: "Tap a store or walk into its door")
        }
        // Runs every frame; only publish real changes to SwiftUI.
        if session?.hubHint != hint { session?.hubHint = hint }
    }

    private func enterStore(_ store: StoreLevel) {
        guard enterCooldown <= 0 else { return }
        enterCooldown = 1
        AudioManager.shared.playSFX(.door)
        if store.isEndless {
            session?.startStore(store)
        } else {
            session?.moveVector = .zero
            session?.pendingStoreForDifficulty = store
        }
    }

    private func clampToArena(_ node: SKNode) {
        let halfW = arenaSize.width / 2 - 24
        // Never walk below the visible part of the corridor.
        let visibleBottom = visibleTopY - size.height * cameraNode.yScale
        node.position.x = min(max(node.position.x, -halfW), halfW)
        node.position.y = min(max(node.position.y, max(visibleBottom + 66, -arenaSize.height / 2)), wallBoundaryY)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard session?.pendingStoreForDifficulty == nil else { return }
        guard let touch = touches.first else { return }
        let point = touch.location(in: worldNode)
        let hit = worldNode.nodes(at: point)
        for node in hit {
            guard let name = node.name, name.hasPrefix("storefront_"),
                  let storeId = node.userData?["storeId"] as? String,
                  let locked = node.userData?["locked"] as? Bool,
                  let store = StoreLevel.byId(storeId) else { continue }
            if locked {
                updateHint(for: (store: store, index: 0, rect: .zero, locked: true))
                hintHold = 2.5
                AudioManager.shared.playSFX(.ui, volume: 0.4)
            } else {
                enterStore(store)
            }
            return
        }
    }
}
