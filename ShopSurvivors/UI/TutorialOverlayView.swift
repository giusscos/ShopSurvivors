import SwiftUI

struct TutorialOverlayView: View {
    var session: GameSession
    @State private var stepIndex = 0

    private struct Step {
        let art: [String]
        let title: LocalizedStringKey
        let body: LocalizedStringKey
    }

    private var steps: [Step] {
        [
            Step(art: ["player_walk1"], title: "Move",
                 body: session.joystickOnRight
                    ? "Drag anywhere on the right side of the screen to walk."
                    : "Drag anywhere on the left side of the screen to walk."),
            Step(art: ["clerk_pitcher_idle", "companion_idle", "clerk_upseller_idle"], title: "Protect your friend",
                 body: "Clerks chase your friend and drain the budget when they get close."),
            Step(art: ["player_idle", "clerk_closer_walk1"], title: "Fight back",
                 body: "Your weapons fire on their own. Walk into clerks to shove them away."),
            Step(art: ["coupon"], title: "Drop a LURE",
                 body: "Tap LURE to drop a coupon that distracts clerks, or drag to aim it."),
            Step(art: ["xp_orb", "proj_laser", "icon_speed"], title: "Level up",
                 body: "Beaten clerks drop XP gems. Collect them to choose upgrades."),
        ]
    }

    var body: some View {
        let step = steps[stepIndex]
        let isLast = stepIndex + 1 >= steps.count
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()

            VStack(spacing: 12) {
                HStack(alignment: .bottom, spacing: 14) {
                    ForEach(step.art, id: \.self) { PixelImage($0, height: 70) }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 92)
                .background(Theme.teal.opacity(0.16), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                Text(step.title)
                    .font(Theme.font(24, .black))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                Text(step.body)
                    .font(Theme.font(15, .medium))
                    .foregroundStyle(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 12) {
                    Button("Skip") {
                        Theme.tapFeedback()
                        session.skipTutorial()
                    }
                    .buttonStyle(GameButtonStyle.secondary)

                    HStack(spacing: 6) {
                        ForEach(steps.indices, id: \.self) { i in
                            Capsule()
                                .fill(i == stepIndex ? Theme.orange : .white.opacity(0.25))
                                .frame(width: i == stepIndex ? 18 : 8, height: 7)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement()
                    .accessibilityLabel("Step \(stepIndex + 1) of \(steps.count)")

                    Button(isLast ? "Got it" : "Next") {
                        Theme.tapFeedback()
                        if isLast { session.completeTutorial() } else { stepIndex += 1 }
                    }
                    .buttonStyle(GameButtonStyle())
                }
            }
            .padding(18)
            .frame(maxWidth: 440)
            .cardPanel()
            .padding(.horizontal, 20)
            .tabletScale()
        }
    }
}
