import SwiftUI
import SpriteKit

struct GameContainerView: View {
    var session: GameSession
    let store: StoreLevel

    @State private var scene: GameScene
    @State private var joystickVector: CGVector = .zero

    init(session: GameSession, store: StoreLevel) {
        self.session = session
        self.store = store
        let s = GameScene(size: CGSize(width: 844, height: 390))
        s.scaleMode = .resizeFill
        s.configure(session: session, store: store)
        _scene = State(initialValue: s)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Keep SpriteView outside HUD observation so pitch/budget ticks don't rebuild SKView.
                SpriteView(scene: scene, preferredFramesPerSecond: UIScreen.main.maximumFramesPerSecond)
                    .ignoresSafeArea()

                DangerVignette(session: session)

                GameplayHUDOverlay(
                    session: session,
                    store: store,
                    joystickVector: $joystickVector,
                    viewSize: geo.size
                )

                if session.isPausedForUpgrade {
                    UpgradePickerView(session: session)
                }

                if session.isTutorialActive {
                    TutorialOverlayView(session: session)
                }

                if session.isPaused {
                    PauseOverlayView(session: session)
                }

                if session.outcome != nil {
                    ResultView(session: session, store: store)
                }
            }
            .coordinateSpace(name: "game")
        }
        .onAppear {
            joystickVector = .zero
            session.moveVector = .zero
            AudioManager.shared.playMusic(forceRestart: false)
            Haptics.prepare()
        }
        .onChange(of: joystickVector.dx) { _, _ in
            session.moveVector = joystickVector
        }
        .onChange(of: joystickVector.dy) { _, _ in
            session.moveVector = joystickVector
        }
    }
}

/// Red edge glow while the budget is being drained, stronger as it runs out.
private struct DangerVignette: View {
    var session: GameSession

    var body: some View {
        let _ = session.hudRevision
        let left = session.budget / max(1, session.startingBudget)
        let low = left < 0.3 ? 0.35 : 0
        let strength = session.outcome == nil ? low + (session.isFriendUnderPressure ? 0.3 : 0) : 0
        GeometryReader { geo in
            RadialGradient(
                colors: [.clear, Theme.red.opacity(0.9)],
                center: .center,
                startRadius: geo.size.width * 0.32,
                endRadius: geo.size.width * 0.62
            )
        }
        .opacity(strength)
        .animation(session.reducedFX ? nil : .easeOut(duration: 0.25), value: strength)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Isolated so `hudRevision` and budget ticks only invalidate this layer — not SpriteView.
private struct GameplayHUDOverlay: View {
    var session: GameSession
    let store: StoreLevel
    @Binding var joystickVector: CGVector
    let viewSize: CGSize

    var body: some View {
        ZStack {
            // Below the buttons, so LURE and pause always win a touch.
            joystickArea

            VStack(spacing: 8) {
                topHUD
                message
                Spacer(minLength: 0)
                bottomHUD
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
    }

    // MARK: - Top

    private var topHUD: some View {
        let _ = session.hudRevision
        return ZStack(alignment: .top) {
            HStack(alignment: .top) {
                wallet
                Spacer()
                HStack(spacing: 8) {
                    if session.showFPS { fpsBadge }
                    IconButton(systemName: "pause.fill", label: "Pause") { session.togglePause() }
                        .disabled(session.outcome != nil || session.isPausedForUpgrade || session.isAimingCoupon || session.isTutorialActive)
                }
            }
            timerBadge
        }
    }

    private var wallet: some View {
        let left = max(0, session.budget / max(1, session.startingBudget))
        let color = left < 0.3 ? Theme.red : Theme.green
        return HStack(spacing: 10) {
            PixelImage("icon_budget", height: 32)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(verbatim: session.formatMoney(session.budget))
                        .font(Theme.font(17, .black))
                        .monospacedDigit()
                        .foregroundStyle(color)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(width: 82, alignment: .leading)
                    bar(left, color: color, height: 11)
                }
                HStack(spacing: 8) {
                    Text("LV \(session.playerLevel)")
                        .font(Theme.font(12, .black))
                        .monospacedDigit()
                        .foregroundStyle(Theme.teal)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(width: 82, alignment: .leading)
                    bar(CGFloat(session.xp) / CGFloat(max(1, session.xpToNext)), color: Theme.teal, height: 7)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .hudPanel()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Budget \(session.formatMoney(session.budget)), level \(session.playerLevel)")
    }

    private func bar(_ fraction: CGFloat, color: Color, height: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            Capsule().fill(.white.opacity(0.16))
            Capsule().fill(color).frame(width: 118 * min(1, max(0, fraction)))
        }
        .frame(width: 118, height: height)
        .clipShape(Capsule())
    }

    private var timerBadge: some View {
        let ending = !store.isEndless && session.timeRemaining <= 10
        return Text(verbatim: session.formatClock(store.isEndless ? session.runElapsed : session.timeRemaining.rounded(.up)))
            .font(Theme.font(24, .black))
            .monospacedDigit()
            .foregroundStyle(store.isEndless ? Theme.purple : (ending ? Theme.gold : .white))
            .padding(.horizontal, 16)
            .padding(.vertical, 5)
            .hudPanel()
    }

    private var fpsBadge: some View {
        let fps = session.displayedFPS
        return VStack(alignment: .trailing, spacing: 2) {
            Text(verbatim: "\(fps) FPS")
                .foregroundStyle(fps >= 50 ? Theme.green : (fps >= 28 ? Theme.gold : Theme.red))
            Text(verbatim: "\(session.displayedNodeCount) nodes")
                .foregroundStyle(.white.opacity(0.65))
        }
        .font(.system(size: 11, weight: .bold, design: .monospaced))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .hudPanel()
    }

    @ViewBuilder
    private var message: some View {
        let _ = session.hudRevision
        if session.isAimingCoupon {
            banner(Text("Release to drop LURE"), color: Theme.orange)
        } else if !session.pickupToast.isEmpty {
            banner(Text(verbatim: session.pickupToast), color: Theme.teal)
        } else if session.runElapsed < 4, !session.isTutorialActive {
            banner(store.isEndless ? Text("Last as long as you can") : Text("Protect your friend until time runs out"), color: Theme.gold)
        }
    }

    private func banner(_ text: Text, color: Color) -> some View {
        text
            .font(Theme.font(14, .heavy))
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
            .hudPanel(cornerRadius: 18)
            .allowsHitTesting(false)
    }

    // MARK: - Bottom

    @ViewBuilder
    private var joystickArea: some View {
        let _ = session.hudRevision
        let blocked = session.isPaused || session.isPausedForUpgrade || session.isTutorialActive || session.outcome != nil
        if !GameControllerManager.shared.isConnected, !GameControllerManager.shared.keyboardActive {
            VirtualJoystick(vector: $joystickVector, size: session.joystickSize, onRight: session.joystickOnRight, locked: blocked)
                .frame(width: viewSize.width * 0.46, height: viewSize.height * 0.74)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: session.joystickOnRight ? .bottomTrailing : .bottomLeading)
                .opacity((blocked ? 0.3 : 1) * session.joystickOpacity)
        }
    }

    private var bottomHUD: some View {
        let _ = session.hudRevision
        return HStack(alignment: .bottom, spacing: 12) {
            if session.joystickOnRight {
                lureButton
                weaponSlots
                Spacer()
            } else {
                Spacer()
                weaponSlots
                lureButton
            }
        }
    }

    private var weaponSlots: some View {
        HStack(spacing: 6) {
            ForEach(session.weapons) { weapon in
                PixelImage(weapon.kind.spriteName, height: 26)
                    .frame(width: 40, height: 40)
                    .hudPanel(cornerRadius: 10)
                    .overlay(alignment: .bottomTrailing) {
                        Text(verbatim: "\(weapon.level)")
                            .font(Theme.font(11, .black))
                            .foregroundStyle(Theme.ink)
                            .frame(minWidth: 16, minHeight: 16)
                            .background(Theme.gold, in: Circle())
                            .offset(x: 4, y: 4)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(weapon.kind.displayName), level \(weapon.level)")
            }
        }
        .padding(.bottom, 6)
        .allowsHitTesting(false)
    }

    private var canAim: Bool {
        session.couponCooldown <= 0 && session.outcome == nil && !session.isPausedForUpgrade
            && !session.isPaused && !session.isTutorialActive
    }

    private var lureButton: some View {
        let ready = session.couponCooldown <= 0
        let charge = ready ? 1 : 1 - session.couponCooldown / max(0.1, session.couponMaxCooldown)
        return ZStack {
            Circle()
                .fill(ready ? Theme.orange : Theme.ink.opacity(0.74))
            Circle()
                .strokeBorder(.white.opacity(0.25), lineWidth: 5)
            Circle()
                .inset(by: 2.5)
                .trim(from: 0, to: charge)
                .stroke(Theme.gold, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 1) {
                PixelImage("coupon", height: 26)
                    .opacity(ready ? 1 : 0.5)
                Text("LURE", comment: "Button that drops a coupon which attracts the clerks. Keep very short.")
                    .font(Theme.font(12, .black))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(width: 58)
                    .foregroundStyle(ready ? Theme.ink : .white.opacity(0.6))
            }
        }
        .frame(width: 80, height: 80)
        .scaleEffect(session.isAimingCoupon ? 1.12 : 1)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named("game"))
                .onChanged { value in
                    guard canAim else { return }
                    session.beginCouponAim()
                    session.couponAimWorld = aimPoint(for: value)
                }
                .onEnded { value in
                    guard session.isAimingCoupon else { return }
                    session.couponAimWorld = aimPoint(for: value)
                    session.requestCouponDeploy()
                }
        )
        .allowsHitTesting(canAim)
        .accessibilityLabel("LURE")
        .accessibilityHint("Drops a coupon that distracts clerks")
    }

    /// A quick tap drops the LURE beside the player; dragging out of the button aims it.
    private func aimPoint(for value: DragGesture.Value) -> CGPoint? {
        guard hypot(value.translation.width, value.translation.height) > 24 else { return nil }
        let dx = (value.location.x - viewSize.width / 2) * session.cameraScale
        let dy = (viewSize.height / 2 - value.location.y) * session.cameraScale
        return CGPoint(x: session.cameraWorldPosition.x + dx, y: session.cameraWorldPosition.y + dy)
    }
}
