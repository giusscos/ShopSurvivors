import SwiftUI

struct PauseOverlayView: View {
    @Bindable var session: GameSession

    var body: some View {
        ZStack {
            Color.black.opacity(0.62)
                .ignoresSafeArea()

            HStack(alignment: .top, spacing: 18) {
                VStack(spacing: 10) {
                    Text("PAUSED")
                        .font(Theme.font(26, .black))
                        .foregroundStyle(Theme.teal)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Spacer(minLength: 0)
                    Button {
                        Theme.tapFeedback()
                        session.resume()
                    } label: {
                        Text("Resume").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(GameButtonStyle())
                    Button {
                        Theme.tapFeedback()
                        if let store = session.currentStore { session.startStore(store) }
                    } label: {
                        Text("Restart").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(GameButtonStyle.secondary)
                    Button {
                        Theme.tapFeedback()
                        session.goLevelSelect()
                    } label: {
                        Text("Quit Store").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(GameButtonStyle.secondary)
                }
                .frame(width: 190)

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        weapons
                        QuickSettings(session: session)
                    }
                }
                .scrollIndicators(.visible)
            }
            .padding(18)
            .frame(maxWidth: 580, maxHeight: 310)
            .cardPanel()
            .padding(.horizontal, 20)
            .tabletScale()
        }
    }

    private var weapons: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(session.weapons) { weapon in
                HStack(spacing: 10) {
                    PixelImage(weapon.kind.spriteName, height: 28)
                        .frame(width: 34)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: weapon.kind.displayName)
                            .font(Theme.font(14, .bold))
                            .foregroundStyle(.white)
                        Text(verbatim: weapon.kind.blurb)
                            .font(Theme.font(11, .medium))
                            .foregroundStyle(.white.opacity(0.65))
                    }
                    Spacer(minLength: 4)
                    Text("LV \(weapon.level)")
                        .font(Theme.font(13, .black))
                        .foregroundStyle(Theme.gold)
                }
            }
        }
        .padding(12)
        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// The toggles worth reaching mid-run.
private struct QuickSettings: View {
    @Bindable var session: GameSession
    @State private var musicOn = AudioManager.shared.musicEnabled
    @State private var sfxOn = AudioManager.shared.sfxEnabled

    var body: some View {
        VStack(spacing: 10) {
            Toggle("Music", isOn: $musicOn)
                .onChange(of: musicOn) { _, on in AudioManager.shared.musicEnabled = on }
            Toggle("Sound Effects", isOn: $sfxOn)
                .onChange(of: sfxOn) { _, on in AudioManager.shared.sfxEnabled = on }
            Toggle("Haptics", isOn: $session.hapticsEnabled)
            Toggle("Reduce motion & FX", isOn: $session.reducedFX)
        }
        .font(Theme.font(14, .semibold))
        .foregroundStyle(.white)
        .tint(Theme.orange)
        .padding(12)
        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
