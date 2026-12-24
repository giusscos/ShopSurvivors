import SwiftUI

struct ContentView: View {
    @State private var session = GameSession()
    @Environment(\.scenePhase) private var scenePhase

    #if DEBUG
    private func startDemoIfRequested() {
        switch DemoMode.screen {
        case "hub":
            session.goLevelSelect()
            DemoMode.markReady(after: 3)
        case "settings": session.goSettings()
        case "help": session.goHowToPlay()
        case "title": session.goTitle()
        case "intro": session.requestLoreIntroReplay()
        case "difficulty":
            session.goLevelSelect()
            session.pendingStoreForDifficulty = StoreLevel.all[0]
        default: break
        }
        guard let id = DemoMode.store, let store = StoreLevel.byId(id) else { return }
        if DemoMode.screen == "tutorial" {
            session.hasCompletedTutorial = false
        } else {
            // Registered defaults last for this launch only, so the real tutorial still shows later.
            UserDefaults.standard.register(defaults: ["hasCompletedTutorial": true])
        }
        session.startStore(store)
        guard !DemoMode.shot else { return } // GameScene stages these itself.
        Task {
            try? await Task.sleep(for: .seconds(4))
            switch DemoMode.screen {
            case "won": session.endRun(won: true, storeId: store.id)
            case "lost": session.endRun(won: false, storeId: store.id)
            case "pause": session.togglePause()
            case "upgrade":
                session.presentUpgrades([
                    UpgradeOffer(kind: .unlockWeapon, weapon: .barcodeLaser),
                    UpgradeOffer(kind: .weaponLevel, weapon: store.startingWeapon),
                    UpgradeOffer(kind: .willpower),
                ])
            default: break
            }
        }
    }
    #endif

    var body: some View {
        ZStack {
            Group {
                switch session.screen {
                case .intro:
                    LoreIntroView(session: session)
                case .title:
                    TitleView(session: session)
                case .howToPlay:
                    HowToPlayView(session: session)
                case .settings:
                    SettingsView(session: session)
                case .benchmark:
                    BenchmarkView(session: session)
                case .levelSelect:
                    MallHubView(session: session)
                case .playing(let storeId):
                    if let store = StoreLevel.byId(storeId) {
                        GameContainerView(session: session, store: store)
                            .id(session.runID)
                    } else {
                        MallHubView(session: session)
                    }
                }
            }

            if let store = session.pendingStoreForDifficulty {
                DifficultyPickerView(store: store) { tier in
                    session.startStore(store.withDifficulty(tier))
                } onCancel: {
                    session.pendingStoreForDifficulty = nil
                }
                .transition(.opacity)
                .zIndex(1)
            }
        }
        .animation(.easeOut(duration: 0.18), value: session.pendingStoreForDifficulty?.id)
        .preferredColorScheme(.dark)
        .statusBarHidden(true)
        .task {
            Haptics.prepare()
            GameCenterManager.shared.authenticate()
            GameControllerManager.shared.startMonitoring()
            #if DEBUG
            startDemoIfRequested()
            #endif
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .inactive || phase == .background {
                session.pauseForBackground()
            }
            if phase == .background {
                AudioManager.shared.suspendSFX()
            }
        }
    }
}

#Preview {
    ContentView()
}
