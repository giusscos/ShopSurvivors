import SwiftUI

struct HowToPlayView: View {
    var session: GameSession

    var body: some View {
        ZStack {
            Theme.backdrop
                .ignoresSafeArea()

            VStack(spacing: 8) {
                ScreenHeader(title: "HOW TO PLAY") { session.leaveHowToPlay() }

                ScrollView {
                    HStack(alignment: .top, spacing: 14) {
                        section("The basics") {
                            row("player_idle", Text("Move"), Text("Drag anywhere on the joystick side to walk. Change hand in Settings."))
                            row("companion_idle", Text("Protect your friend"), Text("Your friend browses on their own. Clerks that get close drain the budget."))
                            row("coupon", Text("Drop a LURE"), Text("Tap LURE to drop a coupon that distracts clerks, or drag to aim it."))
                            row("xp_orb", Text("Level up"), Text("Beaten clerks drop XP gems. Collect them to choose upgrades."))
                            row("icon_budget", Text("Win the run"), Text("Have budget left when the timer hits 0:00 to unlock the next store."))
                        }
                        section("Meet the clerks") {
                            ForEach(ClerkType.allCases) { clerk in
                                row("\(clerk.spriteName)_idle", Text(verbatim: clerk.displayName), Text(verbatim: clerk.blurb))
                            }
                            row("prop_endless", Text(verbatim: StoreLevel.endless.name), Text("Clear all three stores to unlock an endless run."))
                        }
                    }
                    .padding(.bottom, 12)
                }
            }
            .padding(.horizontal, 12)
        }
    }

    private func section<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(Theme.font(15, .black))
                .foregroundStyle(Theme.gold)
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func row(_ art: String, _ title: Text, _ detail: Text) -> some View {
        HStack(alignment: .center, spacing: 12) {
            PixelImage(art, height: 40)
                .frame(width: 48)
            VStack(alignment: .leading, spacing: 2) {
                title
                    .font(Theme.font(15, .bold))
                    .foregroundStyle(.white)
                detail
                    .font(Theme.font(13, .medium))
                    .foregroundStyle(.white.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Back button and centered title, shared by the full-screen pages.
struct ScreenHeader: View {
    let title: LocalizedStringKey
    let onBack: () -> Void

    var body: some View {
        ZStack {
            Text(title)
                .font(Theme.font(19, .black))
                .foregroundStyle(Theme.teal)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 60)
            HStack {
                IconButton(systemName: "chevron.left", label: "Back") {
                    Theme.tapFeedback()
                    onBack()
                }
                Spacer(minLength: 0)
            }
        }
        .padding(.top, 8)
    }
}

#Preview { HowToPlayView(session: GameSession()) }
