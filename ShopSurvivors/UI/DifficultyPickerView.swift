import SwiftUI

struct DifficultyPickerView: View {
    let store: StoreLevel
    let onSelect: (DifficultyTier) -> Void
    var onCancel: (() -> Void)? = nil

    var body: some View {
        ZStack {
            Color.black.opacity(0.6)
                .ignoresSafeArea()
                .onTapGesture {
                    dismiss()
                }

            VStack(spacing: 12) {
                VStack(spacing: 4) {
                    Text(verbatim: store.name.localizedUppercase)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(store.accentColor))
                    Text("Choose Difficulty")
                        .font(.system(size: 20, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                }

                HStack(alignment: .top, spacing: 12) {
                    ForEach(DifficultyTier.allCases) { tier in
                        difficultyCard(tier)
                            .frame(maxWidth: .infinity)
                    }
                }

                Button("Cancel") { dismiss() }
                    .font(Theme.font(15, .semibold))
                    .foregroundStyle(.white.opacity(0.8))
                    .frame(minWidth: 120, minHeight: 44)
                    .contentShape(Rectangle())
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 12)
            .frame(maxWidth: 580)
            .cardPanel(accent: store.accentColor)
            .padding(.horizontal, 20)
            .tabletScale()
        }
    }

    private func dismiss() {
        AudioManager.shared.playSFX(.ui)
        Haptics.ui()
        onCancel?()
    }

    private func difficultyCard(_ tier: DifficultyTier) -> some View {
        let variant = store.withDifficulty(tier)
        return Button {
            AudioManager.shared.playSFX(.ui)
            Haptics.ui()
            onSelect(tier)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(tier.displayName)
                    .font(Theme.font(18, .black))
                    .foregroundStyle(tier.accentColor)

                Text(tier.blurb)
                    .font(Theme.font(12, .medium))
                    .foregroundStyle(.white.opacity(0.75))
                    .multilineTextAlignment(.leading)
                    .lineLimit(2, reservesSpace: true)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, alignment: .topLeading)

                Rectangle()
                    .fill(Color.white.opacity(0.12))
                    .frame(height: 1)
                    .padding(.vertical, 3)

                VStack(alignment: .leading, spacing: 4) {
                    statRow("Budget", String(format: "$%.0f", Double(variant.startingBudget)))
                    if !store.isEndless {
                        statRow("Time", clock(variant.duration))
                    }
                    statRow("Max clerks", "\(variant.maxClerks)")
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white.opacity(0.06))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(tier.accentColor.opacity(0.55), lineWidth: 1.5)
                    )
            )
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func clock(_ seconds: TimeInterval) -> String {
        String(format: "%d:%02d", Int(seconds) / 60, Int(seconds) % 60)
    }

    private func statRow(_ label: LocalizedStringKey, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.65))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
        }
    }
}
