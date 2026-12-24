import SwiftUI
import SpriteKit

struct MallHubView: View {
    var session: GameSession
    @State private var scene: StoreHubScene
    @State private var joystickVector: CGVector = .zero
    /// Remounts the joystick to cancel any in-progress drag when the picker opens/closes.
    @State private var joystickEpoch = 0
    @State private var gameCenterTapped = false

    private var isDifficultyPickerOpen: Bool {
        session.pendingStoreForDifficulty != nil
    }

    init(session: GameSession) {
        self.session = session
        let s = StoreHubScene(size: CGSize(width: 844, height: 390))
        s.scaleMode = .resizeFill
        s.configure(session: session)
        _scene = State(initialValue: s)
    }

    var body: some View {
        ZStack {
            SpriteView(scene: scene, preferredFramesPerSecond: UIScreen.main.maximumFramesPerSecond)
                .ignoresSafeArea()
                .id("\(session.unlockedStoreIndex)-\(session.mallCleared)-\(session.bestScoresRevision)")

            if !GameControllerManager.shared.isConnected && !GameControllerManager.shared.keyboardActive {
                mallJoystick
            }

            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    IconButton(systemName: "chevron.left", label: "Back") {
                        Theme.tapFeedback()
                        session.goTitle()
                    }
                    AudioMuteButtons()
                    Spacer()
                    IconButton(
                        systemName: GameCenterManager.shared.isAuthenticated ? "trophy.fill" : "trophy",
                        label: "Leaderboards and achievements"
                    ) {
                        Theme.tapFeedback()
                        gameCenterTapped = true
                        _ = GameCenterManager.shared.showDashboard()
                    }
                    IconButton(systemName: "gearshape.fill", label: "Settings") {
                        Theme.tapFeedback()
                        session.goSettings()
                    }
                }

                Spacer()

                Text(verbatim: hint)
                    .font(Theme.font(14, .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .hudPanel(cornerRadius: 18)
                    .allowsHitTesting(false)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .onAppear {
            joystickVector = .zero
            session.moveVector = .zero
            AudioManager.shared.playMusic(forceRestart: false)
        }
        .onChange(of: joystickVector.dx) { _, _ in
            guard !isDifficultyPickerOpen else { return }
            session.moveVector = joystickVector
        }
        .onChange(of: joystickVector.dy) { _, _ in
            guard !isDifficultyPickerOpen else { return }
            session.moveVector = joystickVector
        }
        .onChange(of: session.pendingStoreForDifficulty) { _, _ in
            joystickVector = .zero
            session.moveVector = .zero
            joystickEpoch += 1
        }
        .onChange(of: session.unlockedStoreIndex) { _, _ in
            rebuildScene()
        }
        .onChange(of: session.mallCleared) { _, _ in
            rebuildScene()
        }
        .onChange(of: session.bestScoresRevision) { _, _ in
            rebuildScene()
        }
    }

    private func rebuildScene() {
        let s = StoreHubScene(size: CGSize(width: 844, height: 390))
        s.scaleMode = .resizeFill
        s.configure(session: session)
        scene = s
    }

    /// Game Center problems only matter after the player taps the trophy, so they share this line.
    private var hint: String {
        if gameCenterTapped, !GameCenterManager.shared.isAuthenticated,
           let message = GameCenterManager.shared.statusMessage {
            return message
        }
        return session.hubHint
    }

    private var mallJoystick: some View {
        GeometryReader { geo in
            VirtualJoystick(
                vector: $joystickVector,
                size: session.joystickSize,
                onRight: session.joystickOnRight,
                locked: isDifficultyPickerOpen
            )
            .id(joystickEpoch)
            // Bottom strip only, so storefronts above stay tappable.
            .frame(width: geo.size.width * 0.42, height: min(150, geo.size.height * 0.4))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: session.joystickOnRight ? .bottomTrailing : .bottomLeading)
        }
        .opacity(session.joystickOpacity)
    }
}
