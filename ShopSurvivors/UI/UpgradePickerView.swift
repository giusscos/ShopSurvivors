import SwiftUI

struct UpgradePickerView: View {
    var session: GameSession
    @State private var shown = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.62)
                .ignoresSafeArea()

            VStack(spacing: 12) {
                VStack(spacing: 2) {
                    Text("LEVEL UP!")
                        .font(Theme.font(30, .black))
                        .foregroundStyle(Theme.gold)
                        .shadow(color: Theme.ink, radius: 0, y: 3)
                    Text("Pick a deal")
                        .font(Theme.font(14, .semibold))
                        .foregroundStyle(.white.opacity(0.8))
                }

                HStack(spacing: 14) {
                    ForEach(Array(session.upgradeOffers.enumerated()), id: \.element.id) { index, offer in
                        UpgradeCard(offer: offer, currentLevel: currentLevel(of: offer)) {
                            session.applyUpgrade(offer)
                        }
                        .offset(y: shown || session.reducedFX ? 0 : 60)
                        .opacity(shown ? 1 : 0)
                        .animation(.spring(response: 0.34, dampingFraction: 0.72).delay(Double(index) * 0.06), value: shown)
                    }
                }
                .frame(maxWidth: 640)
            }
            .padding(.horizontal, 24)
            .tabletScale()
            // Ignore taps while cards fly in: thumbs are still down from steering.
            .allowsHitTesting(shown)
        }
        .task(id: session.upgradeOffers.first?.id) {
            shown = false
            try? await Task.sleep(for: .milliseconds(120))
            shown = true
        }
    }

    private func currentLevel(of offer: UpgradeOffer) -> Int? {
        guard offer.kind == .weaponLevel else { return nil }
        return session.weapons.first { $0.kind == offer.weapon }?.level
    }
}

private struct UpgradeCard: View {
    let offer: UpgradeOffer
    let currentLevel: Int?
    let onPick: () -> Void

    private var accent: Color {
        switch offer.kind {
        case .unlockWeapon: Theme.gold
        case .weaponLevel: Theme.teal
        case .budgetRefill: Theme.green
        default: Theme.orange
        }
    }

    var body: some View {
        Button(action: onPick) {
            VStack(spacing: 6) {
                badge
                PixelImage(offer.kind.iconName(weapon: offer.weapon), height: 50)
                    .frame(width: 72, height: 58)
                    .background(accent.opacity(0.18), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                Text(offer.kind.title(weapon: offer.weapon))
                    .font(Theme.font(16, .heavy))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(offer.kind.blurb(weapon: offer.weapon))
                    .font(Theme.font(12, .medium))
                    .foregroundStyle(.white.opacity(0.75))
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.center)
                    .frame(maxHeight: .infinity, alignment: .top)
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .frame(height: 196)
            .cardPanel(accent: accent, cornerRadius: 16)
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Applies this upgrade")
    }

    private var badge: some View {
        Group {
            if offer.kind == .unlockWeapon {
                Text("NEW", comment: "Badge on an upgrade card for a weapon the player does not own yet")
            } else if let currentLevel {
                Text("LV \(currentLevel) → \(currentLevel + 1)")
            } else {
                Text("BOOST", comment: "Badge on an upgrade card that improves a stat")
            }
        }
        .font(Theme.font(11, .black))
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 10)
        .padding(.vertical, 3)
        .background(accent, in: Capsule())
    }
}

struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}
