import GameController
import SpriteKit
import SwiftUI
import UIKit

@MainActor
final class GameScene: SKScene {
    private weak var session: GameSession?
    private var store: StoreLevel!

    private var player: PlayerNode!
    private var companion: CompanionNode!
    private var worldNode = SKNode()
    private var entityNode = SKNode()

    private var clerks: [ClerkNode] = []
    private var projectiles: [ProjectileNode] = []
    private var coupons: [CouponNode] = []
    private var xpOrbs: [XPOrbNode] = []
    private var interestPoints: [CGPoint] = []
    private var shelfRects: [CGRect] = []
    private var shelfGrid = SpatialGrid(cellSize: 128)
    /// Shelf width scales per store; see `shelfSize`.
    private let shelfFootprint = CGSize(width: 64, height: 32)
    private var clerkGrid = SpatialGrid(cellSize: 64)
    private var clerkUpdateParity = 0

    private var spawnTimer: TimeInterval = 0
    private var weaponCooldowns: [WeaponKind: TimeInterval] = [:]
    private var elapsed: TimeInterval = 0
    private var cameraNode = SKCameraNode()
    private var shakeTime: TimeInterval = 0

    private var priceAuraRing: SKSpriteNode?
    private var aimGhost: SKNode?
    private var arenaSize = CGSize(width: 1400, height: 900)
    private var shoveSFXCooldown: TimeInterval = 0
    /// Edge-detect player↔clerk overlap so shove SFX/haptics are not spammed every frame.
    private var wasShovingClerks = false
    private var controllerConnectObserver: NSObjectProtocol?
    private var lastUpdateTime: TimeInterval = 0
    private var hitFeedbackCooldown: TimeInterval = 0
    private var defeatSFXCooldown: TimeInterval = 0
    private var hudPublishAccumulator: TimeInterval = 0
    private var couponLureScanAccum: TimeInterval = 0
    private var walkableInterestPoints: [CGPoint] = []
    private var weaponHitBuffer: [ClerkNode] = []
    private var clerkPool: [ClerkType: [ClerkNode]] = [:]
    private var bagPulsePool: [SKSpriteNode] = []
    private var laserConePool: [SKSpriteNode] = []
    private var projectilePool: [ProjectileNode] = []
    private var orbPool: [XPOrbNode] = []
    private var fxPool: [SKSpriteNode] = []
    private var activeFloaters = 0
    private let maxFloaters = 18
    private var companionBubble: SKSpriteNode?
    /// Budget lost since the last "-$" popup over the friend.
    private var unreportedDrain: CGFloat = 0
    private var drainPopupTimer: TimeInterval = 0
    private let friendMarker = SKNode()
    private let friendMarkerArrow = SKSpriteNode(texture: FXTextures.arrow)
    private let friendMarkerDisc = SKSpriteNode(texture: FXTextures.softCircle)
    private var separationParity = 0
    private weak var skView: SKView?
    private var fpsLastTime: TimeInterval = 0
    private var fpsFrameCount = 0
    private var fpsAccum: TimeInterval = 0
    private var hapticPrepareAccum: TimeInterval = 0
    private var activePitchLabels = 0
    private let maxPitchLabels = 3

    func configure(session: GameSession, store: StoreLevel) {
        self.session = session
        self.store = store
    }

    override func didMove(to view: SKView) {
        backgroundColor = UIColor(store.wallColor)
        Sprites.preload()
        physicsWorld.gravity = .zero
        isUserInteractionEnabled = true
        lastUpdateTime = 0
        fpsLastTime = 0
        fpsFrameCount = 0
        fpsAccum = 0
        skView = view
        view.preferredFramesPerSecond = UIScreen.main.maximumFramesPerSecond
        view.ignoresSiblingOrder = true
        view.allowsTransparency = false

        addChild(worldNode)
        worldNode.addChild(entityNode)

        buildArena()
        spawnPlayerAndCompanion()

        camera = cameraNode
        addChild(cameraNode)
        cameraNode.position = player.position
        fitCamera()
        buildFriendMarker()

        setupControllerHandlers()
        Haptics.prepare()
        controllerConnectObserver = NotificationCenter.default.addObserver(
            forName: .GCControllerDidConnect, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.setupControllerHandlers() }
        }
    }

    override func willMove(from view: SKView) {
        if let controllerConnectObserver {
            NotificationCenter.default.removeObserver(controllerConnectObserver)
            self.controllerConnectObserver = nil
        }
        lastUpdateTime = 0
        fpsLastTime = 0
        fpsFrameCount = 0
        fpsAccum = 0
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        fitCamera()
    }

    /// Tall screens (iPad, unfolded phones) zoom in instead of showing a tiny store.
    private func fitCamera() {
        guard size.height > 0 else { return }
        let scale = min(1, 540 / size.height)
        cameraNode.setScale(scale)
        session?.cameraScale = scale
    }

    private func buildArena() {
        interestPoints.removeAll()
        shelfRects.removeAll()
        walkableInterestPoints.removeAll()

        worldNode.addChild(Sprites.floor(named: "floor_\(store.baseId)", covering: CGSize(width: arenaSize.width + 256, height: arenaSize.height + 256)))
        buildWalls()
        placeShelves()

        for _ in 0..<10 {
            for _ in 0..<8 {
                let candidate = randomArenaPoint(margin: 100)
                if isWalkable(candidate, radius: 14) {
                    interestPoints.append(candidate)
                    break
                }
            }
        }

        // Drop any browse spots that later shelves covered.
        interestPoints = interestPoints.filter { isWalkable($0, radius: 14) }
        if interestPoints.isEmpty {
            interestPoints.append(.zero)
        }
        walkableInterestPoints = interestPoints
        shelfGrid.rebuild(count: shelfRects.count) { CGPoint(x: shelfRects[$0].midX, y: shelfRects[$0].midY) }
    }

    private func buildWalls() {
        let wall = UIColor(store.wallColor)
        let trim = UIColor(store.accentColor)
        let halfW = arenaSize.width / 2, halfH = arenaSize.height / 2
        let thickness: CGFloat = 400

        func block(_ color: UIColor, _ rect: CGRect, z: CGFloat = Layer.wall) {
            let node = SKSpriteNode(color: color, size: rect.size)
            node.position = CGPoint(x: rect.midX, y: rect.midY)
            node.zPosition = z
            worldNode.addChild(node)
        }
        let full = arenaSize.width + thickness * 2
        block(wall, CGRect(x: -full / 2, y: halfH, width: full, height: thickness))
        block(wall, CGRect(x: -full / 2, y: -halfH - thickness, width: full, height: thickness))
        block(wall, CGRect(x: -halfW - thickness, y: -halfH, width: thickness, height: arenaSize.height))
        block(wall, CGRect(x: halfW, y: -halfH, width: thickness, height: arenaSize.height))
        // Skirting board, and a soft shadow under the back wall.
        block(trim, CGRect(x: -halfW, y: halfH, width: arenaSize.width, height: 10), z: Layer.wall + 1)
        block(UIColor.black.withAlphaComponent(0.12), CGRect(x: -halfW, y: halfH - 12, width: arenaSize.width, height: 12), z: Layer.wall + 1)
        block(trim, CGRect(x: -halfW - 6, y: -halfH, width: 6, height: arenaSize.height), z: Layer.wall + 1)
        block(trim, CGRect(x: halfW, y: -halfH, width: 6, height: arenaSize.height), z: Layer.wall + 1)
        block(trim, CGRect(x: -halfW, y: -halfH - 6, width: arenaSize.width, height: 6), z: Layer.wall + 1)

        for x in stride(from: -halfW + 60, through: halfW - 60, by: 184) {
            let plant = SKSpriteNode(texture: Sprites.texture("prop_plant"), size: CGSize(width: 42, height: 59.5))
            plant.anchorPoint = CGPoint(x: 0.5, y: 0)
            plant.position = CGPoint(x: x, y: halfH - 8)
            plant.zPosition = Layer.wall + 2
            worldNode.addChild(plant)
        }
    }

    private func placeShelves() {
        // Electronics is laid out in aisles; the other stores scatter their fixtures.
        var aisleSlots: [CGPoint] = []
        if store.baseId == "electronics" {
            for row in -1...1 {
                for column in -2...2 where !(row == 0 && column == 0) {
                    aisleSlots.append(CGPoint(x: CGFloat(column) * 240, y: CGFloat(row) * 230))
                }
            }
            aisleSlots.shuffle()
        }

        let scale: CGFloat = store.baseId == "grocery" ? 1.12 : 1
        let footprint = CGSize(width: shelfFootprint.width * scale, height: shelfFootprint.height * scale)
        let art = CGSize(width: 74 * scale, height: 62.9 * scale)
        let texture = Sprites.texture("prop_\(store.baseId)")
        var centers: [CGPoint] = []
        var attempts = 0
        while centers.count < store.shelfCount, attempts < store.shelfCount * 12 {
            attempts += 1
            let pos: CGPoint
            if store.baseId == "electronics" {
                guard let slot = aisleSlots.popLast() else { break }
                pos = CGPoint(x: slot.x + .random(in: -20...20), y: slot.y + .random(in: -16...16))
            } else {
                pos = randomArenaPoint(margin: 100)
            }
            guard hypot(pos.x, pos.y) >= 160,
                  !centers.contains(where: { abs($0.x - pos.x) < 130 && abs($0.y - pos.y) < 110 }) else { continue }
            centers.append(pos)

            let rect = CGRect(
                x: pos.x - footprint.width / 2, y: pos.y - footprint.height / 2,
                width: footprint.width, height: footprint.height
            )
            shelfRects.append(rect)

            let prop = SKSpriteNode(texture: texture, size: art)
            prop.anchorPoint = CGPoint(x: 0.5, y: 0)
            prop.position = CGPoint(x: pos.x, y: rect.minY - 4)
            prop.zPosition = Layer.standing(feetY: rect.minY)
            let shadow = SKSpriteNode(texture: FXTextures.shadow, size: CGSize(width: art.width * 1.12, height: 26))
            shadow.position = CGPoint(x: 0, y: 4)
            shadow.zPosition = Layer.shadowOffset
            prop.addChild(shadow)
            worldNode.addChild(prop)

            // Browse spots beside shelves (clear of collision boxes)
            let sideSpots = [
                CGPoint(x: pos.x, y: pos.y - 52),
                CGPoint(x: pos.x, y: pos.y + 52),
                CGPoint(x: pos.x - 58, y: pos.y),
                CGPoint(x: pos.x + 58, y: pos.y),
            ]
            for spot in sideSpots.shuffled().prefix(2) {
                interestPoints.append(clampPoint(spot))
            }
        }
    }

    private func randomArenaPoint(margin: CGFloat) -> CGPoint {
        CGPoint(
            x: .random(in: -arenaSize.width / 2 + margin...arenaSize.width / 2 - margin),
            y: .random(in: -arenaSize.height / 2 + margin...arenaSize.height / 2 - margin)
        )
    }

    private func spawnPlayerAndCompanion() {
        player = PlayerNode()
        player.position = CGPoint(x: -40, y: 0)
        entityNode.addChild(player)

        companion = CompanionNode()
        companion.position = CGPoint(x: 80, y: 40)
        companion.browseTarget = interestPoints.randomElement()
        #if DEBUG
        if DemoMode.shot { companion.browseTarget = CGPoint(x: -60, y: 20) }
        #endif
        entityNode.addChild(companion)
    }

    override func update(_ currentTime: TimeInterval) {
        #if DEBUG
        if DemoMode.frozen { return }
        if DemoMode.isActive {
            driveDemo()
            let start = CACurrentMediaTime()
            step(currentTime)
            if DemoMode.stress { DemoMode.record(since: start, clerks: clerks.count, nodes: entityNode.children.count) }
            return
        }
        #endif
        step(currentTime)
    }

    #if DEBUG
    /// Circles the friend, picks the first upgrade, and (in stress runs) keeps the store full.
    private func driveDemo() {
        guard let session, session.outcome == nil else { return }
        let orbit = elapsed * 1.6
        let goal = CGPoint(x: companion.position.x + cos(orbit) * 62, y: companion.position.y + sin(orbit) * 62)
        session.moveVector = CGVector(dx: goal.x - player.position.x, dy: goal.y - player.position.y)
        if session.isPausedForUpgrade, !(DemoMode.screen == "upgrade" && (DemoMode.staged || !DemoMode.shot)),
           let offer = session.upgradeOffers.first {
            session.applyUpgrade(offer)
        }
        if DemoMode.shot { stageShot(session: session) }
        guard DemoMode.stress || DemoMode.shot else { return }
        if DemoMode.video {
            session.budget = max(session.budget, session.startingBudget * 0.55)
        } else {
            session.budget = session.startingBudget * (DemoMode.shot ? 0.78 : 1)
            session.timeRemaining = DemoMode.shot ? 47 : 60
        }
        if session.weapons.count < WeaponKind.allCases.count {
            session.weapons = WeaponKind.allCases.map { OwnedWeapon(kind: $0, level: 3) }
        }
        while clerks.count < (DemoMode.shot ? 32 : 60) { spawnClerk(type: store.weightedClerk()) }
    }

    /// Waits until clerks crowd the friend, then triggers the requested moment.
    private func stageShot(session: GameSession) {
        guard !DemoMode.staged else { return }
        let friend = companion.position
        let near = clerks.filter { hypot($0.position.x - friend.x, $0.position.y - friend.y) < 230 }.count
        guard elapsed > 9, near >= 8 || elapsed > 22 else { return }
        DemoMode.staged = true
        if DemoMode.video { DemoMode.markReady() }
        Task {
            if DemoMode.video { try? await Task.sleep(for: .seconds(1.5)) }
            switch DemoMode.screen {
            case "lure":
                session.beginCouponAim()
                session.requestCouponDeploy()
                try? await Task.sleep(for: .seconds(0.9))
            case "upgrade":
                session.presentUpgrades([
                    UpgradeOffer(kind: .weaponLevel, weapon: .barcodeLaser),
                    UpgradeOffer(kind: .weaponLevel, weapon: store.startingWeapon),
                    UpgradeOffer(kind: .willpower),
                ])
                try? await Task.sleep(for: .seconds(1.5))
            case "won":
                session.clerksDefeated = 164
                session.playerLevel = 9
                elapsed = store.duration
                session.runElapsed = elapsed
                if DemoMode.video {
                    session.timeRemaining = 2.5
                } else {
                    session.endRun(won: true, storeId: store.id)
                    try? await Task.sleep(for: .seconds(1.5))
                }
            default: break
            }
            guard !DemoMode.video else { return }
            DemoMode.frozen = true
            isPaused = true
            DemoMode.markReady(after: 0.4)
        }
    }
    #endif

    private func step(_ currentTime: TimeInterval) {
        guard let session, session.outcome == nil else { return }
        sampleFPS(currentTime: currentTime, session: session)
        if GameControllerManager.shared.isConnected {
            GameControllerManager.shared.pollMovement(into: session)
        }
        if GCKeyboard.coalesced != nil {
            GameControllerManager.shared.pollKeyboard(into: session)
        }
        if session.isGameplayFrozen {
            lastUpdateTime = currentTime
            syncAimGhost(session: session)
            return
        }

        let rawDt: TimeInterval
        if lastUpdateTime == 0 {
            rawDt = 1.0 / 60.0
        } else {
            rawDt = currentTime - lastUpdateTime
        }
        lastUpdateTime = currentTime
        // Clamp so background hitch / debugger pause doesn't explode simulation.
        let dt = min(max(rawDt, 0), 1.0 / 20.0)

        elapsed += dt
        session.runElapsed = elapsed
        shoveSFXCooldown = max(0, shoveSFXCooldown - dt)
        hitFeedbackCooldown = max(0, hitFeedbackCooldown - dt)
        defeatSFXCooldown = max(0, defeatSFXCooldown - dt)
        hudPublishAccumulator += dt
        hapticPrepareAccum += dt
        if hapticPrepareAccum >= 2.0 {
            hapticPrepareAccum = 0
            Haptics.prepare()
        }

        updateTimer(dt: dt, session: session)
        updatePlayer(dt: dt, session: session)
        updateCompanion(dt: dt)
        updateClerks(dt: dt, session: session)
        let crowded = clerks.count >= 24
        separationParity ^= 1
        if !clerks.isEmpty {
            clerkGrid.rebuild(count: clerks.count) { clerks[$0].position }
        }
        if !crowded || separationParity == 0 {
            separateClerks(rebuild: false)
        }
        // On skipped frames the pack flags keep last frame's value; clearing them here used to
        // halve the Upseller's group bonus exactly when the store was crowded.
        pushClerksWithPlayer()
        updateBudgetDrain(dt: dt, session: session)
        updateSpawner(dt: dt, session: session)
        updateWeapons(dt: dt, session: session)
        syncPriceAura(session: session)
        updateProjectiles(dt: dt)
        updateCoupons(dt: dt, session: session)
        updateXPOrbs(dt: dt, session: session)
        updateCamera(dt: dt)
        sortByDepth()
        updateFriendMarker(session: session)
        syncAimGhost(session: session)
        handleCouponDeploy(session: session)

        if hudPublishAccumulator >= 1.0 / 12.0 {
            hudPublishAccumulator = 0
            session.publishHUD()
        }
    }

    private func sampleFPS(currentTime: TimeInterval, session: GameSession) {
        guard session.showFPS else {
            if fpsLastTime != 0 {
                fpsLastTime = 0
                fpsFrameCount = 0
                fpsAccum = 0
                skView?.showsNodeCount = false
                skView?.showsDrawCount = false
            }
            return
        }
        if fpsLastTime == 0 {
            skView?.showsNodeCount = true
            skView?.showsDrawCount = true
        }
        if fpsLastTime == 0 {
            fpsLastTime = currentTime
            return
        }
        let frameDt = currentTime - fpsLastTime
        fpsLastTime = currentTime
        // Ignore debugger / background gaps so the counter doesn't spike to 1–2 FPS.
        guard frameDt > 0, frameDt < 1.0 else { return }
        fpsFrameCount += 1
        fpsAccum += frameDt
        if fpsAccum >= 0.5 {
            session.displayedFPS = max(0, Int((Double(fpsFrameCount) / fpsAccum).rounded()))
            session.displayedNodeCount = entityNode.children.count
            fpsFrameCount = 0
            fpsAccum = 0
            session.publishHUD()
        }
    }

    // MARK: - Coupon aim (touch)

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let session, session.isAimingCoupon, let touch = touches.first else { return }
        let point = touch.location(in: entityNode)
        session.couponAimWorld = clampPoint(point)
        syncAimGhost(session: session)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let session, session.isAimingCoupon, let touch = touches.first else { return }
        let point = touch.location(in: entityNode)
        session.couponAimWorld = clampPoint(point)
        syncAimGhost(session: session)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let session, session.isAimingCoupon else { return }
        if let touch = touches.first {
            session.couponAimWorld = clampPoint(touch.location(in: entityNode))
        }
        session.requestCouponDeploy()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        session?.cancelCouponAim()
        clearAimGhost()
    }

    private func syncAimGhost(session: GameSession) {
        guard session.isAimingCoupon else {
            clearAimGhost()
            return
        }
        let target = session.couponAimWorld ?? CGPoint(x: player.position.x + 80, y: player.position.y)
        if aimGhost == nil {
            let ghost = CouponNode()
            ghost.alpha = 0.55
            ghost.life = 999
            entityNode.addChild(ghost)
            aimGhost = ghost
        }
        aimGhost?.position = target
    }

    private func clearAimGhost() {
        aimGhost?.removeFromParent()
        aimGhost = nil
    }

    private func handleCouponDeploy(session: GameSession) {
        guard session.couponDeployRequested else { return }
        session.couponDeployRequested = false
        let point = session.couponAimWorld ?? CGPoint(x: player.position.x + 80, y: player.position.y)
        session.isAimingCoupon = false
        clearAimGhost()
        deployCoupon(at: clampPoint(point), session: session)
    }

    private func deployCoupon(at point: CGPoint, session: GameSession) {
        guard session.couponCooldown <= 0 else { return }
        session.couponCooldown = session.couponMaxCooldown
        session.publishHUD(force: true)

        let coupon = CouponNode()
        coupon.position = point
        entityNode.addChild(coupon)
        coupons.append(coupon)

        for clerk in clerks {
            let dist = hypot(clerk.position.x - coupon.position.x, clerk.position.y - coupon.position.y)
            if dist <= coupon.lureRadius {
                clerk.lureTarget = coupon.position
                clerk.lureTimeRemaining = 3.5
            }
        }
        AudioManager.shared.playSFX(.coupon)
        session.noteLureDeployed()
        Haptics.ui()
    }

    // MARK: - Controller Support

    private func setupControllerHandlers() {
        guard session != nil,
              let pad = GCController.controllers().first?.extendedGamepad else { return }

        // A / Cross → deploy a coupon lure ahead of the player
        pad.buttonA.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            Task { @MainActor [weak self] in
                guard let self, let session = self.session else { return }
                guard session.couponCooldown <= 0,
                      session.outcome == nil,
                      !session.isPausedForUpgrade,
                      !session.isPaused,
                      !session.isTutorialActive else { return }
                let forward = self.player.facing
                let point = CGPoint(
                    x: self.player.position.x + forward.dx * 80,
                    y: self.player.position.y + forward.dy * 80
                )
                self.deployCoupon(at: self.clampPoint(point), session: session)
            }
        }

        // Menu / Options → toggle pause
        pad.buttonMenu.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            Task { @MainActor [weak self] in
                self?.session?.togglePause()
            }
        }
    }

    // MARK: - Systems

    private func updateTimer(dt: TimeInterval, session: GameSession) {
        if store.isEndless {
            // Endless: survive until budget hits 0 — no timed win.
            session.timeRemaining = elapsed
        } else {
            session.timeRemaining = max(0, session.timeRemaining - dt)
            if session.timeRemaining <= 0 {
                session.publishHUD(force: true)
                session.endRun(won: session.budget > 0, storeId: store.id)
            }
        }
        if session.couponCooldown > 0 {
            session.couponCooldown = max(0, session.couponCooldown - dt)
        }
    }

    private func updatePlayer(dt: TimeInterval, session: GameSession) {
        let input = session.moveVector
        let len = hypot(input.dx, input.dy)
        // Joystick still steers while aiming a coupon (other thumb).
        let moving = len > 0.05
        if moving {
            let nx = input.dx / len
            let ny = input.dy / len
            player.facing = CGVector(dx: nx, dy: ny)
            let speed = player.baseSpeed * session.moveSpeedMultiplier
            let previous = player.position
            player.position.x += nx * speed * CGFloat(dt)
            player.position.y += ny * speed * CGFloat(dt)
            clampToArena(player)
            resolveShelfCollision(player, radius: 14, previous: previous)
        }
        player.walk.update(sprite: player, moving: moving, facingDX: player.facing.dx, dt: dt)
    }

    private func updateCompanion(dt: TimeInterval) {
        if companion.chatCooldown > 0 {
            companion.chatCooldown -= dt
        }

        if companion.browsePause > 0 {
            companion.browsePause -= dt
            companion.walk.update(sprite: companion, moving: false, facingDX: companion.facingDX, dt: dt)
            return
        }

        if companion.browseTarget == nil || reached(companion.position, companion.browseTarget!) {
            beginCompanionBrowse()
            companion.walk.update(sprite: companion, moving: false, facingDX: companion.facingDX, dt: dt)
            return
        }

        guard let target = companion.browseTarget else { return }
        companion.facingDX = target.x - companion.position.x
        let beforeDist = hypot(target.x - companion.position.x, target.y - companion.position.y)
        moveCompanionToward(target, dt: dt)

        let afterDist = hypot(target.x - companion.position.x, target.y - companion.position.y)
        if afterDist < companion.lastProgressDist - 1.5 {
            companion.lastProgressDist = afterDist
            companion.stuckTimer = 0
        } else if afterDist >= beforeDist - 0.5 {
            companion.stuckTimer += dt
            if companion.stuckTimer > 1.4 {
                // Give up on unreachable / blocked targets and pick a new aisle.
                companion.browseTarget = nil
                companion.stuckTimer = 0
                companion.lastProgressDist = .greatestFiniteMagnitude
            }
        }

        companion.walk.update(sprite: companion, moving: true, facingDX: companion.facingDX, dt: dt)
    }

    private func beginCompanionBrowse() {
        companion.browsePause = TimeInterval.random(in: 0.8...2.2)
        companion.browseTarget = pickCompanionInterestPoint()
        #if DEBUG
        if DemoMode.shot { companion.browseTarget = CGPoint(x: .random(in: -130...130), y: .random(in: -80...80)) }
        #endif
        companion.stuckTimer = 0
        companion.lastProgressDist = .greatestFiniteMagnitude
        maybeCompanionChat()
    }

    private func pickCompanionInterestPoint() -> CGPoint? {
        let options = walkableInterestPoints.filter { !reached(companion.position, $0) }
        if let pick = options.randomElement() { return pick }
        return walkableInterestPoints.randomElement()
    }

    /// Direct move, then axis slides if a shelf blocks the path.
    private func moveCompanionToward(_ target: CGPoint, dt: TimeInterval) {
        let speed = companion.browseSpeed * CGFloat(dt)
        let dx = target.x - companion.position.x
        let dy = target.y - companion.position.y
        let dist = max(1, hypot(dx, dy))
        let previous = companion.position

        companion.position.x += dx / dist * speed
        companion.position.y += dy / dist * speed
        clampToArena(companion)
        resolveShelfCollision(companion, radius: 13, previous: previous)

        let moved = hypot(companion.position.x - previous.x, companion.position.y - previous.y)
        if moved >= speed * 0.35 { return }

        // Slide along the freer axis to go around shelf corners.
        let xDir: CGFloat = dx >= 0 ? 1 : -1
        let yDir: CGFloat = dy >= 0 ? 1 : -1

        companion.position = previous
        companion.position.x += xDir * speed
        clampToArena(companion)
        resolveShelfCollision(companion, radius: 13, previous: previous)
        let afterX = companion.position
        let movedX = abs(afterX.x - previous.x)

        companion.position = previous
        companion.position.y += yDir * speed
        clampToArena(companion)
        resolveShelfCollision(companion, radius: 13, previous: previous)
        let afterY = companion.position
        let movedY = abs(afterY.y - previous.y)

        if movedX >= movedY, movedX > speed * 0.35 {
            companion.position = afterX
        } else if movedY > speed * 0.35 {
            companion.position = afterY
        } else {
            companion.position = previous
        }
    }

    private func maybeCompanionChat() {
        guard companion.chatCooldown <= 0 else { return }
        guard Double.random(in: 0...1) < 0.72 else { return }
        // The friend goes quiet while being pitched, so the bubble never hides a clerk's line.
        guard session?.isFriendUnderPressure != true else { return }
        guard let line = CompanionNode.shoppingLines.randomElement() else { return }
        companion.chatCooldown = TimeInterval.random(in: 3.5...6.5)
        if session?.reducedFX != true {
            spawnCompanionChat(line)
        }
        AudioManager.shared.playSFX(.companion, volume: 0.65)
    }

    private func reached(_ a: CGPoint, _ b: CGPoint) -> Bool {
        hypot(a.x - b.x, a.y - b.y) < 18
    }

    private func isWalkable(_ point: CGPoint, radius: CGFloat) -> Bool {
        for rect in shelfRects {
            let nearestX = min(max(point.x, rect.minX), rect.maxX)
            let nearestY = min(max(point.y, rect.minY), rect.maxY)
            let dx = point.x - nearestX
            let dy = point.y - nearestY
            if dx * dx + dy * dy < radius * radius {
                return false
            }
        }
        return true
    }

    private func updateClerks(dt: TimeInterval, session: GameSession) {
        clerkUpdateParity ^= 1
        let companionPos = companion.position
        // Clerks farther than this from the friend update on alternating frames.
        let nearRadiusSq: CGFloat = 320 * 320
        let crowded = clerks.count >= 24

        for (index, clerk) in clerks.enumerated() {
            let dxC = clerk.position.x - companionPos.x
            let dyC = clerk.position.y - companionPos.y
            let distToFriendSq = dxC * dxC + dyC * dyC
            let isNear = distToFriendSq <= nearRadiusSq
            let hasKnockback = clerk.knockbackVelocity.dx != 0 || clerk.knockbackVelocity.dy != 0

            // Far idle-ish clerks: half-rate sim with 2× step (keeps average speed).
            if crowded, !isNear, !hasKnockback, (index & 1) != clerkUpdateParity {
                clerk.pitchCooldown = max(0, clerk.pitchCooldown - dt)
                continue
            }
            let stepDt = (crowded && !isNear && !hasKnockback) ? dt * 2 : dt

            var moving = false
            var facing: CGFloat = clerk.facingDX

            if clerk.lureTimeRemaining > 0, let lure = clerk.lureTarget {
                clerk.lureTimeRemaining -= stepDt
                let before = clerk.position
                moveClerk(clerk, toward: lure, speed: clerk.clerkType.moveSpeed * 1.15, dt: stepDt)
                facing = clerk.position.x - before.x
                moving = true
                if clerk.lureTimeRemaining <= 0 {
                    clerk.lureTarget = nil
                }
            } else {
                let before = clerk.position
                moveClerk(clerk, toward: companionPos, speed: clerk.clerkType.moveSpeed, dt: stepDt)
                facing = clerk.position.x - before.x
                let mdx = clerk.position.x - before.x
                let mdy = clerk.position.y - before.y
                moving = mdx * mdx + mdy * mdy > 0.04
            }

            if hasKnockback {
                let previous = clerk.position
                clerk.position.x += clerk.knockbackVelocity.dx * CGFloat(stepDt)
                clerk.position.y += clerk.knockbackVelocity.dy * CGFloat(stepDt)
                // Per-second decay: a flat 0.85 per frame halved every shove on 120 Hz screens.
                let decay = CGFloat(pow(0.85, stepDt * 60))
                clerk.knockbackVelocity.dx *= decay
                clerk.knockbackVelocity.dy *= decay
                let kvx = clerk.knockbackVelocity.dx
                let kvy = clerk.knockbackVelocity.dy
                if kvx * kvx + kvy * kvy < 25 {
                    clerk.knockbackVelocity = .zero
                }
                resolveShelfCollision(clerk, radius: 12, previous: previous)
                moving = true
            }
            clampToArena(clerk)
            clerk.facingDX = facing
            clerk.pitchCooldown = max(0, clerk.pitchCooldown - stepDt)
            if clerk.colorBlendFactor > 0 {
                clerk.colorBlendFactor = max(0, clerk.colorBlendFactor - CGFloat(stepDt) * 6)
            }
            // Skip walk anim swaps for far clerks when crowded — big texture upload savings.
            if isNear || !crowded {
                clerk.walk.update(sprite: clerk, moving: moving, facingDX: clerk.facingDX, dt: stepDt)
            }
        }
    }

    /// Soft push via spatial grid (near-linear). Also marks upseller pack neighbors.
    private func separateClerks(rebuild: Bool = true) {
        let count = clerks.count
        guard count > 1 else {
            clerks.first?.hasPackNeighbor = false
            return
        }

        let minDist: CGFloat = 20
        let minDistSq = minDist * minDist
        let packDistSq: CGFloat = 70 * 70

        for clerk in clerks {
            clerk.hasPackNeighbor = false
        }

        if rebuild {
            clerkGrid.rebuild(count: count) { clerks[$0].position }
        }

        // cellSize 64 → radius 1 covers soft-push; pack (~70) is usually in-range too.
        for i in 0..<count {
            let a = clerks[i]
            let ap = a.position
            clerkGrid.forEachNearby(to: ap, cellsRadius: 1) { j in
                guard j > i else { return }
                let b = clerks[j]
                let dx = b.position.x - ap.x
                let dy = b.position.y - ap.y
                let distSq = dx * dx + dy * dy
                guard distSq < packDistSq else { return }

                if a.clerkType == .upseller { a.hasPackNeighbor = true }
                if b.clerkType == .upseller { b.hasPackNeighbor = true }

                guard distSq < minDistSq else { return }
                if distSq < 0.01 {
                    a.position.x -= 1
                    b.position.x += 1
                    return
                }
                let dist = sqrt(distSq)
                let push = (minDist - dist) * 0.5
                let nx = dx / dist
                let ny = dy / dist
                a.position.x -= nx * push
                a.position.y -= ny * push
                b.position.x += nx * push
                b.position.y += ny * push
            }
        }
    }

    private func pushClerksWithPlayer() {
        let pushRadius: CGFloat = 30
        let pushRadiusSq = pushRadius * pushRadius
        var shoving = false
        let px = player.position.x
        let py = player.position.y
        // Reuse clerk grid from separation when available; rebuild if empty.
        if clerkGrid.isEmpty, !clerks.isEmpty {
            clerkGrid.rebuild(count: clerks.count) { clerks[$0].position }
        }
        clerkGrid.forEachNearby(to: player.position, cellsRadius: 1) { index in
            let clerk = clerks[index]
            let dx = clerk.position.x - px
            let dy = clerk.position.y - py
            let distSq = dx * dx + dy * dy
            guard distSq < pushRadiusSq, distSq > 0.01 else { return }
            let dist = sqrt(distSq)
            let strength: CGFloat = 260
            clerk.knockbackVelocity = CGVector(dx: dx / dist * strength, dy: dy / dist * strength)
            shoving = true
        }
        // Rising edge only — sustained overlap used to fire haptics/SFX ~5×/sec and hitch the main thread.
        if shoving, !wasShovingClerks, shoveSFXCooldown <= 0 {
            AudioManager.shared.playSFX(.shove, volume: 0.7)
            Haptics.shove()
            shoveSFXCooldown = 0.35
        }
        wasShovingClerks = shoving
    }

    private func moveClerk(_ clerk: ClerkNode, toward target: CGPoint, speed: CGFloat, dt: TimeInterval) {
        let dx = target.x - clerk.position.x
        let dy = target.y - clerk.position.y
        let distSq = dx * dx + dy * dy
        guard distSq > 16 else { return }
        let dist = sqrt(distSq)
        let previous = clerk.position
        clerk.position.x += dx / dist * speed * CGFloat(dt)
        clerk.position.y += dy / dist * speed * CGFloat(dt)
        resolveShelfCollision(clerk, radius: 12, previous: previous)
    }

    private func updateBudgetDrain(dt: TimeInterval, session: GameSession) {
        var totalDrain: CGFloat = 0
        var pitchLine: String?
        let cx = companion.position.x
        let cy = companion.position.y

        // Reuse the clerk grid built by separateClerks this frame (cellSize 64 > max pitch radius 55).
        ensureClerkGrid()
        clerkGrid.forEachNearby(to: companion.position, cellsRadius: 1) { index in
            let clerk = clerks[index]
            let dx = clerk.position.x - cx
            let dy = clerk.position.y - cy
            let radius = clerk.clerkType.pitchRadius
            guard dx * dx + dy * dy <= radius * radius else { return }

            var rate = clerk.clerkType.drainPerSecond
            if clerk.clerkType == .upseller, clerk.hasPackNeighbor {
                rate *= clerk.clerkType.packBonus
            }
            rate *= session.willpowerMultiplier
            totalDrain += rate * CGFloat(dt)

            if clerk.pitchCooldown <= 0 {
                pitchLine = clerk.clerkType.pitchLines.randomElement()
                clerk.pitchCooldown = TimeInterval.random(in: 1.8...3.2)
                if !session.reducedFX {
                    if let pitchLine { spawnPitchBubble(pitchLine, over: clerk) }
                    // One short shake pulse per pitch — do not refresh every drain frame.
                    shakeTime = max(shakeTime, 0.14)
                }
                // Single voice clip — dual playSFX used to hitch the audio engine on contact.
                AudioManager.shared.playSFX(SFX.clerkVoice(clerk.clerkType), volume: 0.7)
            }
        }

        session.isFriendUnderPressure = totalDrain > 0
        reportDrain(totalDrain, dt: dt, session: session)
        if totalDrain > 0 {
            session.budget = max(0, session.budget - totalDrain)
            if session.budget <= 0 {
                session.publishHUD(force: true)
                session.endRun(won: false, storeId: store.id)
            }
        }
    }

    private func updateSpawner(dt: TimeInterval, session: GameSession) {
        guard clerks.count < store.maxClerks else { return }
        spawnTimer -= dt
        if spawnTimer <= 0 {
            spawnTimer = store.spawnInterval(at: elapsed)
            spawnClerk(type: store.weightedClerk())
            if store.difficultyProgress(elapsed: elapsed) > 0.55, Bool.random() {
                spawnClerk(type: store.weightedClerk())
            }
        }
    }

    private func spawnClerk(type: ClerkType) {
        let clerk = acquireClerk(type: type)
        let edge = Int.random(in: 0...3)
        let halfW = arenaSize.width / 2 - 20
        let halfH = arenaSize.height / 2 - 20
        switch edge {
        case 0: clerk.position = CGPoint(x: CGFloat.random(in: -halfW...halfW), y: halfH)
        case 1: clerk.position = CGPoint(x: CGFloat.random(in: -halfW...halfW), y: -halfH)
        case 2: clerk.position = CGPoint(x: halfW, y: CGFloat.random(in: -halfH...halfH))
        default: clerk.position = CGPoint(x: -halfW, y: CGFloat.random(in: -halfH...halfH))
        }
        entityNode.addChild(clerk)
        clerks.append(clerk)
    }

    private func acquireClerk(type: ClerkType) -> ClerkNode {
        if let clerk = clerkPool[type]?.popLast() {
            clerk.prepareForReuse()
            return clerk
        }
        return ClerkNode(type: type)
    }

    private func releaseClerk(_ clerk: ClerkNode) {
        clerk.prepareForReuse()
        clerk.removeFromParent()
        clerkPool[clerk.clerkType, default: []].append(clerk)
    }

    private func updateWeapons(dt: TimeInterval, session: GameSession) {
        for weapon in session.weapons {
            let cd = weaponCooldowns[weapon.kind, default: 0] - dt
            weaponCooldowns[weapon.kind] = cd
            guard cd <= 0 else { continue }
            weaponCooldowns[weapon.kind] = weapon.kind.cooldown(level: weapon.level)
            fireWeapon(weapon, session: session)
        }
    }

    private func syncPriceAura(session: GameSession) {
        guard let owned = session.weapons.first(where: { $0.kind == .priceTags }) else {
            priceAuraRing?.removeFromParent()
            priceAuraRing = nil
            return
        }
        let radius = owned.kind.auraRadius(level: owned.level)
        if priceAuraRing == nil {
            let ring = SKSpriteNode(texture: FXTextures.auraRing)
            ring.color = SKColor(red: 0.05, green: 0.68, blue: 0.78, alpha: 1)
            ring.colorBlendFactor = 1
            ring.zPosition = Layer.ground
            entityNode.addChild(ring)
            priceAuraRing = ring
            ring.run(.repeatForever(.rotate(byAngle: -.pi * 2, duration: 9)))
            ring.run(.repeatForever(.sequence([
                .fadeAlpha(to: 0.6, duration: 0.55),
                .fadeAlpha(to: 0.95, duration: 0.55)
            ])))
        }
        priceAuraRing?.size = CGSize(width: radius * 2, height: radius * 2)
        priceAuraRing?.position = player.position
    }

    private func fireWeapon(_ owned: OwnedWeapon, session: GameSession) {
        let dmg = owned.kind.damage(level: owned.level)
        playWeaponFireSFX(owned.kind)
        switch owned.kind {
        case .priceTags:
            let radius = owned.kind.auraRadius(level: owned.level)
            let radiusSq = radius * radius
            let px = player.position.x
            let py = player.position.y
            ensureClerkGrid()
            let cells = max(1, Int(ceil(radius / clerkGrid.cellSize)))
            weaponHitBuffer.removeAll(keepingCapacity: true)
            clerkGrid.forEachNearby(to: player.position, cellsRadius: cells) { index in
                let clerk = clerks[index]
                let dx = clerk.position.x - px
                let dy = clerk.position.y - py
                if dx * dx + dy * dy <= radiusSq {
                    weaponHitBuffer.append(clerk)
                }
            }
            // Cap white-flash count — tinting dozens of sprites per tick spikes GPU.
            var flashesLeft = session.reducedFX ? 0 : (clerks.count < 20 ? 6 : 3)
            for clerk in weaponHitBuffer where clerk.parent != nil {
                let flash = flashesLeft > 0
                if flash { flashesLeft -= 1 }
                hitClerk(clerk, damage: dmg, from: player.position, session: session, knockbackStrength: 90, flash: flash)
            }

        case .receipts:
            let targets = nearestClerks(count: min(1 + owned.level / 2, 3))
            for target in targets {
                let proj = projectilePool.popLast() ?? ProjectileNode()
                let dx = target.position.x - player.position.x
                let dy = target.position.y - player.position.y
                let dist = max(1, hypot(dx, dy))
                proj.launch(
                    from: player.position,
                    velocity: CGVector(dx: dx / dist * 320, dy: dy / dist * 320),
                    damage: dmg
                )
                entityNode.addChild(proj)
                projectiles.append(proj)
            }

        case .barcodeLaser:
            let facing = player.facing
            let range = owned.kind.laserRange(level: owned.level)
            let halfAngle = owned.kind.laserHalfAngle(level: owned.level)
            let fLen = max(0.001, hypot(facing.dx, facing.dy))
            let ndx = facing.dx / fLen
            let ndy = facing.dy / fLen
            let cosHalf = cos(halfAngle)
            let rangeSq = range * range
            let farWidth = range * tan(halfAngle) * 2

            if session.reducedFX == false {
                let cone: SKSpriteNode
                if let reused = laserConePool.popLast() {
                    cone = reused
                    cone.removeAllActions()
                    cone.setScale(1)
                    cone.alpha = 0.9
                } else {
                    cone = SKSpriteNode(texture: FXTextures.softWedge, size: CGSize(width: range, height: farWidth))
                    cone.color = SKColor(red: 1, green: 0.22, blue: 0.2, alpha: 1)
                    cone.colorBlendFactor = 1
                    cone.zPosition = Layer.effects
                    cone.anchorPoint = CGPoint(x: 0, y: 0.5)
                }
                cone.size = CGSize(width: range, height: farWidth)
                cone.alpha = 0.9
                cone.position = player.position
                cone.zRotation = atan2(ndy, ndx)
                entityNode.addChild(cone)
                cone.run(SKAction.sequence([
                    SKAction.group([
                        SKAction.sequence([
                            SKAction.fadeAlpha(to: 0.75, duration: 0.08),
                            SKAction.fadeOut(withDuration: 0.32)
                        ]),
                        SKAction.scale(to: 1.12, duration: 0.4)
                    ]),
                    SKAction.run { [weak self] in
                        cone.removeFromParent()
                        self?.laserConePool.append(cone)
                    }
                ]))
            }

            ensureClerkGrid()
            let cells = max(1, Int(ceil(range / clerkGrid.cellSize)))
            weaponHitBuffer.removeAll(keepingCapacity: true)
            let px = player.position.x
            let py = player.position.y
            clerkGrid.forEachNearby(to: player.position, cellsRadius: cells) { index in
                let clerk = clerks[index]
                let dx = clerk.position.x - px
                let dy = clerk.position.y - py
                let distSq = dx * dx + dy * dy
                guard distSq <= rangeSq, distSq > 0 else { return }
                let dist = sqrt(distSq)
                if (dx * ndx + dy * ndy) / dist >= cosHalf {
                    weaponHitBuffer.append(clerk)
                }
            }
            for clerk in weaponHitBuffer where clerk.parent != nil {
                hitClerk(clerk, damage: dmg, from: player.position, session: session)
            }

        case .shoppingBag:
            let radius: CGFloat = 70 + CGFloat(owned.level) * 10
            if session.reducedFX == false {
                let pulse: SKSpriteNode
                if let reused = bagPulsePool.popLast() {
                    pulse = reused
                    pulse.setScale(1)
                    pulse.alpha = 0.55
                } else {
                    pulse = SKSpriteNode(texture: FXTextures.softCircle, size: CGSize(width: radius * 2, height: radius * 2))
                    pulse.color = SKColor(red: 1, green: 0.65, blue: 0.25, alpha: 1)
                    pulse.colorBlendFactor = 1
                    pulse.alpha = 0.55
                    pulse.zPosition = Layer.effects
                }
                pulse.size = CGSize(width: radius * 2, height: radius * 2)
                pulse.position = player.position
                entityNode.addChild(pulse)
                pulse.run(SKAction.sequence([
                    SKAction.group([
                        SKAction.fadeOut(withDuration: 0.35),
                        SKAction.scale(to: 1.3, duration: 0.35)
                    ]),
                    SKAction.run { [weak self] in
                        pulse.removeFromParent()
                        self?.bagPulsePool.append(pulse)
                    }
                ]))
            }
            let radiusSq = radius * radius
            let px = player.position.x
            let py = player.position.y
            ensureClerkGrid()
            let cells = max(1, Int(ceil(radius / clerkGrid.cellSize)))
            weaponHitBuffer.removeAll(keepingCapacity: true)
            clerkGrid.forEachNearby(to: player.position, cellsRadius: cells) { index in
                let clerk = clerks[index]
                let dx = clerk.position.x - px
                let dy = clerk.position.y - py
                if dx * dx + dy * dy <= radiusSq {
                    weaponHitBuffer.append(clerk)
                }
            }
            for clerk in weaponHitBuffer where clerk.parent != nil {
                hitClerk(clerk, damage: dmg, from: player.position, session: session, knockbackStrength: 280, flash: false)
            }
        }
    }

    private func ensureClerkGrid() {
        if clerkGrid.isEmpty, !clerks.isEmpty {
            clerkGrid.rebuild(count: clerks.count) { clerks[$0].position }
        }
    }

    private func playWeaponFireSFX(_ kind: WeaponKind) {
        switch kind {
        // Aura feedback comes from hitClerk (shared cooldown) — avoid double SFX per tick.
        case .priceTags: break
        case .receipts: AudioManager.shared.playSFX(.receipt, volume: 0.4)
        case .barcodeLaser: AudioManager.shared.playSFX(.laser, volume: 0.35)
        case .shoppingBag: AudioManager.shared.playSFX(.bag, volume: 0.45)
        }
    }

    private func updateProjectiles(dt: TimeInterval) {
        guard let session else { return }
        let hitRadiusSq: CGFloat = 22 * 22
        var kept = 0
        for proj in projectiles {
            proj.life -= dt
            proj.position.x += proj.velocity.dx * CGFloat(dt)
            proj.position.y += proj.velocity.dy * CGFloat(dt)
            proj.zRotation += CGFloat(dt) * 9
            let at = proj.position
            ensureClerkGrid()
            var target: ClerkNode?
            clerkGrid.forEachNearby(to: at) { index in
                guard target == nil else { return }
                let clerk = clerks[index]
                let dx = clerk.position.x - at.x
                let dy = clerk.position.y - at.y
                if dx * dx + dy * dy < hitRadiusSq { target = clerk }
            }
            if let target {
                hitClerk(target, damage: proj.damage, from: at, session: session)
                proj.pierceLeft -= 1
            }
            if proj.pierceLeft > 0, proj.life > 0 {
                projectiles[kept] = proj
                kept += 1
            } else {
                proj.removeFromParent()
                projectilePool.append(proj)
            }
        }
        projectiles.removeLast(projectiles.count - kept)
    }

    private func updateCoupons(dt: TimeInterval, session: GameSession) {
        couponLureScanAccum += dt
        let scanLure = couponLureScanAccum >= 0.25
        if scanLure { couponLureScanAccum = 0 }

        var keep: [CouponNode] = []
        for coupon in coupons {
            coupon.life -= dt
            if coupon.life <= 0 {
                coupon.removeFromParent()
            } else {
                if scanLure {
                    let lureRadiusSq = coupon.lureRadius * coupon.lureRadius
                    for clerk in clerks where clerk.lureTarget == nil {
                        let dx = clerk.position.x - coupon.position.x
                        let dy = clerk.position.y - coupon.position.y
                        if dx * dx + dy * dy <= lureRadiusSq {
                            clerk.lureTarget = coupon.position
                            clerk.lureTimeRemaining = min(3.0, coupon.life)
                        }
                    }
                }
                keep.append(coupon)
            }
        }
        coupons = keep
    }

    private func updateXPOrbs(dt: TimeInterval, session: GameSession) {
        let magnetRange: CGFloat = 70 + CGFloat(session.playerLevel) * 4
        let magnetRangeSq = magnetRange * magnetRange
        var kept = 0
        for orb in xpOrbs {
            orb.life -= dt
            if orb.life <= 0 {
                releaseOrb(orb)
                continue
            }
            // Fade out in the last second so despawn is readable.
            if orb.life < 1.0 {
                orb.alpha = CGFloat(orb.life)
            }

            let dx = player.position.x - orb.position.x
            let dy = player.position.y - orb.position.y
            let distSq = dx * dx + dy * dy
            if distSq < 22 * 22 {
                gainXP(orb.amount, session: session)
                if hitFeedbackCooldown <= 0 {
                    AudioManager.shared.playSFX(.xp)
                    hitFeedbackCooldown = 0.05
                }
                releaseOrb(orb)
                continue
            } else if distSq < magnetRangeSq {
                let dist = sqrt(distSq)
                orb.position.x += dx / dist * 220 * CGFloat(dt)
                orb.position.y += dy / dist * 220 * CGFloat(dt)
            }
            xpOrbs[kept] = orb
            kept += 1
        }
        xpOrbs.removeLast(xpOrbs.count - kept)
    }

    private func releaseOrb(_ orb: XPOrbNode) {
        orb.removeFromParent()
        orbPool.append(orb)
    }

    private func hitClerk(
        _ clerk: ClerkNode,
        damage: CGFloat,
        from: CGPoint,
        session: GameSession,
        knockbackStrength: CGFloat = 160,
        flash: Bool? = nil
    ) {
        let dx = clerk.position.x - from.x
        let dy = clerk.position.y - from.y
        let distSq = max(1, dx * dx + dy * dy)
        let dist = sqrt(distSq)
        let kb = CGVector(dx: dx / dist * knockbackStrength, dy: dy / dist * knockbackStrength)
        let allowFlash = flash ?? (!session.reducedFX && clerks.count < 50)
        clerk.applyDamage(damage, knockback: kb, flash: allowFlash)
        if allowFlash {
            spawnFloater("\(Int(damage.rounded()))", at: CGPoint(x: clerk.position.x + .random(in: -8...8), y: clerk.position.y + 26),
                         color: .white, size: 13)
        }

        // One shared feedback window for SFX / haptics (aura/bag can hit 20+ clerks).
        if hitFeedbackCooldown <= 0 {
            AudioManager.shared.playSFX(.hit, volume: 0.5)
            Haptics.hit()
            // Longer gate under load — contact aura used to fire feedback every tick and hitch frames.
            let crowded = clerks.count >= 20
            hitFeedbackCooldown = session.reducedFX ? 0.22 : (crowded ? 0.18 : 0.14)
        }

        if clerk.hp <= 0 {
            defeatClerk(clerk, session: session)
        }
    }

    private func defeatClerk(_ clerk: ClerkNode, session: GameSession) {
        guard let idx = clerks.firstIndex(where: { $0 === clerk }) else { return }
        let last = clerks.count - 1
        if idx < last { clerks[idx] = clerks[last] }
        clerks.removeLast()
        clerkGrid.clear()  // invalidate — removal changes indices, ensureClerkGrid rebuilds on next use
        if defeatSFXCooldown <= 0 {
            AudioManager.shared.playSFX(.defeat)
            defeatSFXCooldown = 0.09
        }

        session.clerksDefeated += 1
        spawnDefeatBurst(at: clerk.position, reducedFX: session.reducedFX)

        let orb = orbPool.popLast() ?? XPOrbNode()
        orb.drop(amount: clerk.clerkType.xpReward, at: clerk.position)
        entityNode.addChild(orb)
        xpOrbs.append(orb)

        clerk.removeAllActions()
        clerk.colorBlendFactor = 0
        clerk.run(SKAction.sequence([
            SKAction.group([
                SKAction.fadeOut(withDuration: 0.16),
                SKAction.scale(to: 0.3, duration: 0.16),
                SKAction.rotate(byAngle: clerk.position.x < player.position.x ? 1.2 : -1.2, duration: 0.16)
            ]),
            SKAction.run { [weak self] in
                self?.releaseClerk(clerk)
            }
        ]))
    }

    private func spawnLevelUpFlash() {
        guard session?.reducedFX != true else { return }
        let flash = SKSpriteNode(texture: FXTextures.softCircle, size: CGSize(width: 80, height: 80))
        flash.color = SKColor(red: 0.3, green: 0.9, blue: 1.0, alpha: 1)
        flash.colorBlendFactor = 1
        flash.alpha = 0.45
        flash.position = player.position
        flash.zPosition = Layer.effects
        entityNode.addChild(flash)
        flash.run(SKAction.sequence([
            SKAction.group([
                SKAction.scale(to: 3.2, duration: 0.35),
                SKAction.fadeOut(withDuration: 0.35)
            ]),
            SKAction.removeFromParent()
        ]))
    }

    private func gainXP(_ amount: Int, session: GameSession) {
        session.xp += amount
        while session.xp >= session.xpToNext {
            session.xp -= session.xpToNext
            session.playerLevel += 1
            session.xpToNext = Int(12 + Double(session.playerLevel) * 7.5)
            spawnLevelUpFlash()
            let offers = generateUpgradeOffers(session: session)
            session.presentUpgrades(offers)
        }
    }

    private func generateUpgradeOffers(session: GameSession) -> [UpgradeOffer] {
        var pool: [UpgradeOffer] = [
            UpgradeOffer(kind: .moveSpeed),
            UpgradeOffer(kind: .couponCooldown),
            UpgradeOffer(kind: .willpower),
            UpgradeOffer(kind: .budgetRefill)
        ]
        for w in session.weapons {
            pool.append(UpgradeOffer(kind: .weaponLevel, weapon: w.kind))
        }
        let owned = Set(session.weapons.map(\.kind))
        for kind in WeaponKind.allCases where !owned.contains(kind) {
            pool.append(UpgradeOffer(kind: .unlockWeapon, weapon: kind))
        }
        return Array(pool.shuffled().prefix(3))
    }

    private func nearestClerks(count: Int) -> [ClerkNode] {
        guard count > 0, !clerks.isEmpty else { return [] }
        let px = player.position.x
        let py = player.position.y
        if clerks.count <= count {
            return clerks.sorted {
                let d0 = ($0.position.x - px) * ($0.position.x - px) + ($0.position.y - py) * ($0.position.y - py)
                let d1 = ($1.position.x - px) * ($1.position.x - px) + ($1.position.y - py) * ($1.position.y - py)
                return d0 < d1
            }
        }

        var best: [(ClerkNode, CGFloat)] = []
        best.reserveCapacity(count)
        for clerk in clerks {
            let dx = clerk.position.x - px
            let dy = clerk.position.y - py
            let distSq = dx * dx + dy * dy
            if best.count < count {
                best.append((clerk, distSq))
                if best.count == count {
                    best.sort { $0.1 < $1.1 }
                }
            } else if distSq < best[count - 1].1 {
                best[count - 1] = (clerk, distSq)
                best.sort { $0.1 < $1.1 }
            }
        }
        return best.map(\.0)
    }

    private func updateCamera(dt: TimeInterval) {
        let target = player.position
        // Time-based so 60 Hz and 120 Hz screens feel the same.
        let blend = 1 - CGFloat(pow(0.88, dt * 60))
        cameraNode.position.x += (target.x - cameraNode.position.x) * blend
        cameraNode.position.y += (target.y - cameraNode.position.y) * blend

        if shakeTime > 0, session?.reducedFX != true {
            shakeTime -= dt
            // Fixed pattern — avoids CGFloat.random allocation/hitches every shake frame.
            let phase = CGFloat(shakeTime * 40)
            cameraNode.position.x += sin(phase) * 2.5
            cameraNode.position.y += cos(phase * 1.3) * 2.5
        } else if shakeTime > 0 {
            shakeTime = 0
        }

        session?.cameraWorldPosition = cameraNode.position
    }

    // MARK: - Feedback

    /// Drains `unreportedDrain` into a "-$4" popup over the friend about twice a second.
    private func reportDrain(_ drain: CGFloat, dt: TimeInterval, session: GameSession) {
        unreportedDrain += drain
        drainPopupTimer -= dt
        guard drainPopupTimer <= 0, unreportedDrain >= 1 else { return }
        drainPopupTimer = 0.45
        let amount = Int(unreportedDrain)
        unreportedDrain -= CGFloat(amount)
        spawnFloater("-$\(amount)", at: CGPoint(x: companion.position.x, y: companion.position.y + 34),
                     color: UIColor(red: 1, green: 0.36, blue: 0.32, alpha: 1), size: 17)
    }

    private func acquireFX(_ texture: SKTexture, size: CGSize) -> SKSpriteNode {
        let node = fxPool.popLast() ?? SKSpriteNode()
        node.texture = texture
        node.size = size
        node.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        node.alpha = 1
        node.zRotation = 0
        node.colorBlendFactor = 0
        node.setScale(1)
        return node
    }

    /// Runs `action`, then returns the node to the pool.
    private func play(_ node: SKSpriteNode, _ action: SKAction, then done: (() -> Void)? = nil) {
        entityNode.addChild(node)
        node.run(action) { [weak self, weak node] in
            done?()
            guard let node else { return }
            node.removeFromParent()
            self?.fxPool.append(node)
        }
    }

    private func spawnFloater(_ text: String, at point: CGPoint, color: UIColor, size: CGFloat) {
        guard activeFloaters < maxFloaters else { return }
        activeFloaters += 1
        let texture = FXTextures.floating(text, color: color, size: size)
        let node = acquireFX(texture, size: texture.size())
        node.position = point
        node.zPosition = Layer.text
        node.setScale(0.6)
        play(node, .sequence([
            .group([.scale(to: 1.1, duration: 0.08), .moveBy(x: 0, y: 8, duration: 0.08)]),
            .group([.moveBy(x: 0, y: 22, duration: 0.45), .sequence([.wait(forDuration: 0.25), .fadeOut(withDuration: 0.2)])])
        ])) { [weak self] in self?.activeFloaters -= 1 }
    }

    private func spawnPitchBubble(_ text: String, over clerk: ClerkNode) {
        guard activePitchLabels < maxPitchLabels else { return }
        activePitchLabels += 1
        let texture = FXTextures.bubble(text, fill: UIColor(red: 1, green: 0.83, blue: 0.3, alpha: 1), textColor: FXTextures.ink)
        let node = acquireFX(texture, size: texture.size())
        node.anchorPoint = CGPoint(x: 0.5, y: 0)
        node.position = CGPoint(x: clerk.position.x, y: clerk.position.y + 30)
        node.zPosition = Layer.text - 10
        node.setScale(0.5)
        play(node, .sequence([
            .scale(to: 1, duration: 0.1),
            .moveBy(x: 0, y: 10, duration: 0.75),
            .fadeOut(withDuration: 0.18)
        ])) { [weak self] in self?.activePitchLabels -= 1 }
    }

    private func spawnCompanionChat(_ text: String) {
        companionBubble?.removeFromParent()
        let bubble = SKSpriteNode(texture: FXTextures.bubble(text, fill: .white, textColor: FXTextures.ink))
        bubble.name = WalkAnimator.tagName
        bubble.anchorPoint = CGPoint(x: 0.5, y: 0)
        bubble.position = CGPoint(x: 0, y: 50)
        bubble.zPosition = Layer.text - 90
        // Attached to the friend so it follows them; start mirrored if they are facing left.
        let facing: CGFloat = companion.xScale < 0 ? -1 : 1
        bubble.xScale = facing
        bubble.alpha = 0
        companion.addChild(bubble)
        companionBubble = bubble
        bubble.run(.sequence([
            .fadeIn(withDuration: 0.12), .wait(forDuration: 1.7), .fadeOut(withDuration: 0.25), .removeFromParent()
        ]))
    }

    /// Coins and a puff where a clerk was sent packing.
    private func spawnDefeatBurst(at point: CGPoint, reducedFX: Bool) {
        guard !reducedFX, activeFloaters < maxFloaters else { return }
        let puff = acquireFX(FXTextures.softCircle, size: CGSize(width: 34, height: 34))
        puff.position = point
        puff.zPosition = Layer.effects
        puff.alpha = 0.8
        play(puff, .group([.scale(to: 1.7, duration: 0.22), .fadeOut(withDuration: 0.22)]))
        // Fewer coins when the store is packed.
        let coins = clerks.count < 30 ? 4 : 2
        for i in 0..<coins {
            let angle = CGFloat(i) / CGFloat(coins) * .pi * 2 + .random(in: -0.4...0.4)
            let coin = acquireFX(Sprites.texture("coin"), size: CGSize(width: 11, height: 11))
            coin.position = point
            coin.zPosition = Layer.effects + 1
            let out = SKAction.moveBy(x: cos(angle) * 26, y: sin(angle) * 18 + 12, duration: 0.2)
            out.timingMode = .easeOut
            let fall = SKAction.group([.moveBy(x: cos(angle) * 8, y: -16, duration: 0.2), .fadeOut(withDuration: 0.2)])
            play(coin, .sequence([out, fall]))
        }
    }

    // MARK: - Depth and friend marker

    private func sortByDepth() {
        player.zPosition = Layer.standing(feetY: player.position.y - 16)
        companion.zPosition = Layer.standing(feetY: companion.position.y - 16)
        for clerk in clerks {
            clerk.zPosition = Layer.standing(feetY: clerk.position.y - 15)
        }
    }

    /// Edge-of-screen marker pointing at the friend, who often wanders out of view.
    private func buildFriendMarker() {
        friendMarkerDisc.size = CGSize(width: 46, height: 46)
        friendMarkerDisc.color = UIColor(red: 1, green: 0.55, blue: 0.25, alpha: 1)
        friendMarkerDisc.colorBlendFactor = 1
        friendMarkerDisc.zPosition = 0
        let face = SKSpriteNode(texture: Sprites.texture("companion_idle"), size: CGSize(width: 24, height: 33))
        face.zPosition = 1
        friendMarkerArrow.zPosition = 1
        friendMarker.addChild(friendMarkerDisc)
        friendMarker.addChild(face)
        friendMarker.addChild(friendMarkerArrow)
        friendMarker.zPosition = Layer.overlay
        friendMarker.isHidden = true
        cameraNode.addChild(friendMarker)
    }

    private func updateFriendMarker(session: GameSession) {
        let scale = cameraNode.xScale
        let dx = (companion.position.x - cameraNode.position.x) / scale
        let dy = (companion.position.y - cameraNode.position.y) / scale
        let halfW = size.width / 2, halfH = size.height / 2
        let visible = abs(dx) < halfW - 6 && abs(dy) < halfH - 6
        friendMarker.isHidden = visible
        guard !visible else { return }
        // Keep clear of the notch and the HUD rows.
        let t = min((halfW - 96) / max(abs(dx), 1), (halfH - 84) / max(abs(dy), 1))
        friendMarker.position = CGPoint(x: dx * t, y: dy * t)
        let angle = atan2(dy, dx)
        friendMarkerArrow.position = CGPoint(x: cos(angle) * 34, y: sin(angle) * 34)
        friendMarkerArrow.zRotation = angle
        let pressured = session.isFriendUnderPressure
        friendMarkerDisc.color = pressured
            ? UIColor(red: 1, green: 0.25, blue: 0.25, alpha: 1)
            : UIColor(red: 1, green: 0.6, blue: 0.28, alpha: 1)
        friendMarker.setScale(pressured && !session.reducedFX ? 1 + 0.12 * abs(sin(elapsed * 9)) : 1)
    }

    private func clampToArena(_ node: SKNode) {
        node.position = clampPoint(node.position)
    }

    /// Push a circular body out of shelf rectangles (manual movement, not physics-driven).
    private func resolveShelfCollision(_ node: SKNode, radius: CGFloat, previous: CGPoint) {
        var p = node.position
        let radiusSq = radius * radius
        if shelfRects.count <= 6 {
            for rect in shelfRects {
                resolveShelfRect(rect, radius: radius, radiusSq: radiusSq, previous: previous, into: &p)
            }
        } else {
            var resolved = p
            shelfGrid.forEachNearby(to: p, cellsRadius: 1) { index in
                resolveShelfRect(
                    shelfRects[index],
                    radius: radius,
                    radiusSq: radiusSq,
                    previous: previous,
                    into: &resolved
                )
            }
            p = resolved
        }
        node.position = p
        clampToArena(node)
    }

    private func resolveShelfRect(
        _ rect: CGRect,
        radius: CGFloat,
        radiusSq: CGFloat,
        previous: CGPoint,
        into p: inout CGPoint
    ) {
        // Cheap AABB reject before nearest-point math.
        if p.x < rect.minX - radius || p.x > rect.maxX + radius
            || p.y < rect.minY - radius || p.y > rect.maxY + radius {
            return
        }
        let nearestX = min(max(p.x, rect.minX), rect.maxX)
        let nearestY = min(max(p.y, rect.minY), rect.maxY)
        let dx = p.x - nearestX
        let dy = p.y - nearestY
        let distSq = dx * dx + dy * dy
        if distSq < radiusSq {
            if distSq < 0.001 {
                p = previous
            } else {
                let dist = sqrt(distSq)
                let push = (radius - dist) / dist
                p.x += dx * push
                p.y += dy * push
            }
        }
    }

    private func clampPoint(_ p: CGPoint) -> CGPoint {
        let m: CGFloat = 24
        return CGPoint(
            x: min(max(p.x, -arenaSize.width / 2 + m), arenaSize.width / 2 - m),
            y: min(max(p.y, -arenaSize.height / 2 + m), arenaSize.height / 2 - m)
        )
    }

}
