import StoreKit
import SwiftUI

struct ResultView: View {
    var session: GameSession
    let store: StoreLevel
    @Environment(\.requestReview) private var requestReview
    @AppStorage("winsSinceInstall") private var wins = 0

    private var won: Bool { session.outcome == .won }

    private var nextStore: StoreLevel? {
        guard won,
              let idx = StoreLevel.all.firstIndex(where: { $0.id == store.baseId }),
              idx + 1 < StoreLevel.all.count else { return nil }
        return StoreLevel.all[idx + 1]
    }

    private var unlocksEndless: Bool {
        won && store.baseId == StoreLevel.all.last?.id
    }

    private var accent: Color {
        store.isEndless ? Theme.purple : (won ? Theme.green : Theme.red)
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.62)
                .ignoresSafeArea()

            VStack(spacing: 12) {
                header
                stats
                footnote
                buttons
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 18)
            .frame(maxWidth: 560)
            .cardPanel(accent: accent)
            .padding(.horizontal, 20)
            .tabletScale()
        }
        .task { await askForReviewIfEarned() }
    }

    private var header: some View {
        HStack(spacing: 14) {
            PixelImage(won ? "companion_idle" : (store.isEndless ? "player_idle" : "clerk_closer_idle"), height: 64)
            VStack(alignment: .leading, spacing: 3) {
                title
                    .font(Theme.font(28, .black))
                    .foregroundStyle(accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                Text(verbatim: store.isEndless ? store.name : "\(store.name) · \(store.difficulty.displayName)")
                    .font(Theme.font(13, .semibold))
                    .foregroundStyle(.white.opacity(0.7))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
            if session.isNewBest {
                Text("NEW BEST!")
                    .font(Theme.font(13, .black))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Theme.gold, in: Capsule())
                    .rotationEffect(.degrees(4))
            }
        }
    }

    private var title: Text {
        if store.isEndless { return Text("RUN OVER") }
        return won ? Text("BUDGET SAVED!") : Text("WALLET WIPED")
    }

    private var stats: some View {
        HStack(spacing: 10) {
            if won {
                stat("Budget left", session.formatMoney(session.budget), Theme.green)
            }
            stat("Time", session.formatClock(session.runElapsed), .white)
            stat("Clerks beaten", "\(session.clerksDefeated)", Theme.orange)
            stat("Level", "\(session.playerLevel)", Theme.teal)
        }
    }

    private func stat(_ label: LocalizedStringKey, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 1) {
            Text(verbatim: value)
                .font(Theme.font(20, .black))
                .monospacedDigit()
                .foregroundStyle(color)
            Text(label)
                .font(Theme.font(11, .semibold))
                .foregroundStyle(.white.opacity(0.65))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var footnote: some View {
        Group {
            if unlocksEndless {
                Text("Unlocked: \(StoreLevel.endless.name)").foregroundStyle(Theme.gold)
            } else if let nextStore {
                Text("Unlocked: \(nextStore.name)").foregroundStyle(Theme.gold)
            } else if !session.isNewBest, let best = session.formattedBest(for: store) {
                Text(verbatim: best).foregroundStyle(Theme.teal)
            } else if !won, !store.isEndless {
                Text("Tip: stay near your friend and drop a LURE when clerks crowd in.")
                    .foregroundStyle(.white.opacity(0.7))
            }
        }
        .font(Theme.font(13, .bold))
        .multilineTextAlignment(.center)
        .lineLimit(2)
        .minimumScaleFactor(0.8)
    }

    private var buttons: some View {
        HStack(spacing: 10) {
            Button {
                Theme.tapFeedback()
                _ = GameCenterManager.shared.showLeaderboard(storeId: store.baseId)
            } label: {
                Image(systemName: "trophy.fill")
            }
            .buttonStyle(GameButtonStyle(color: Theme.blue, foreground: .white, horizontalPadding: 14))
            .accessibilityLabel("Leaderboard")

            Button {
                Theme.tapFeedback()
                session.goLevelSelect()
            } label: {
                Text("Stores").frame(maxWidth: .infinity)
            }
            .buttonStyle(GameButtonStyle.secondary)

            let hasNext = nextStore != nil || unlocksEndless
            Button {
                Theme.tapFeedback()
                session.startStore(store)
            } label: {
                Text("Retry").frame(maxWidth: .infinity)
            }
            .buttonStyle(hasNext ? GameButtonStyle.secondary : GameButtonStyle())

            if hasNext {
                Button {
                    Theme.tapFeedback()
                    if let nextStore {
                        session.pendingStoreForDifficulty = nextStore
                    } else {
                        session.startStore(.endless)
                    }
                } label: {
                    Text("Next Store").frame(maxWidth: .infinity)
                }
                .buttonStyle(GameButtonStyle())
            }
        }
    }

    /// Asks once the player has clearly had a good time; the system caps how often it shows.
    private func askForReviewIfEarned() async {
        guard won else { return }
        wins += 1
        guard wins == 2 || wins == 6 else { return }
        try? await Task.sleep(for: .seconds(1.5))
        guard !Task.isCancelled else { return }
        requestReview()
    }
}
