import SwiftUI

struct TitleView: View {
    var session: GameSession

    var body: some View {
        GeometryReader { geo in
            let insetL = max(geo.safeAreaInsets.leading, 12) + 8
            let insetR = max(geo.safeAreaInsets.trailing, 12) + 8
            let safeTop = max(geo.safeAreaInsets.top, 6)
            let safeBottom = max(geo.safeAreaInsets.bottom, 10)

            ZStack {
                // Background must be sized to the viewport — scaledToFill
                // without a fixed frame expands the ZStack and clips UI.
                Image("title_splash")
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                    .overlay {
                        LinearGradient(
                            colors: [
                                Color.black.opacity(0.55),
                                Color.black.opacity(0.08),
                                Color.black.opacity(0.08),
                                Color.black.opacity(0.72)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    topBar
                        .padding(.top, safeTop)
                        .padding(.leading, insetL)
                        .padding(.trailing, insetR)

                    titleBlock
                        .padding(.top, 8)

                    Spacer(minLength: 24)

                    bottomBlock
                        .padding(.leading, insetL)
                        .padding(.trailing, insetR)
                        .padding(.bottom, safeBottom)
                }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
            }
        }
        .ignoresSafeArea()
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            AudioMuteButtons()
            Spacer(minLength: 0)
            Button("How to Play") {
                Theme.tapFeedback()
                session.goHowToPlay()
            }
            .font(Theme.font(15, .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .frame(height: 44)
            .hudPanel()
            IconButton(systemName: "gearshape.fill", label: "Settings") {
                Theme.tapFeedback()
                session.goSettings()
            }
        }
    }

    private var titleBlock: some View {
        ArcedTitleText(
            segments: [
                ("SHOP ", Color(red: 0.2, green: 0.85, blue: 0.9)),
                ("SURVIVORS", Color(red: 1.0, green: 0.55, blue: 0.25))
            ],
            fontSize: 46,
            arcHeight: 24,
            letterSpacing: 3
        )
        .frame(height: 72)
        .shadow(color: .black.opacity(0.65), radius: 4, y: 2)
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: "Shop Survivors"))
        .accessibilityAddTraits(.isHeader)
    }

    private var bottomBlock: some View {
        VStack(spacing: 12) {
            Text("Protect your friend's budget from relentless sales pitches.")
                .font(Theme.font(14, .bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .shadow(color: .black.opacity(0.8), radius: 3, y: 1)
                .frame(maxWidth: 460)

            Button {
                Theme.tapFeedback()
                session.goLevelSelect()
            } label: {
                Text("ENTER THE MALL").frame(minWidth: 220)
            }
            .buttonStyle(GameButtonStyle(fontSize: 19, horizontalPadding: 28, minHeight: 52))
        }
    }
}

/// Lays letters along an upward arc (center higher than the edges).
private struct ArcedTitleText: View {
    let segments: [(String, Color)]
    var fontSize: CGFloat = 44
    var arcHeight: CGFloat = 36
    var letterSpacing: CGFloat = 2

    private var letters: [(Character, Color)] {
        segments.flatMap { text, color in text.map { ($0, color) } }
    }

    var body: some View {
        let chars = letters
        let count = max(chars.count, 1)

        HStack(spacing: letterSpacing) {
            ForEach(Array(chars.enumerated()), id: \.offset) { index, item in
                let t = count == 1 ? 0.5 : CGFloat(index) / CGFloat(count - 1)
                let centered = t - 0.5
                let y = -arcHeight * cos(centered * .pi)
                let angle = Double(centered) * 20

                Text(verbatim: String(item.0))
                    .font(.system(size: fontSize, weight: .black, design: .rounded))
                    .foregroundStyle(item.1)
                    .shadow(color: Theme.ink, radius: 0, x: 2, y: 0)
                    .shadow(color: Theme.ink, radius: 0, x: -2, y: 0)
                    .shadow(color: Theme.ink, radius: 0, x: 0, y: -2)
                    .shadow(color: Theme.ink, radius: 0, x: 0, y: 4)
                    .rotationEffect(.degrees(angle))
                    .offset(y: y)
            }
        }
    }
}
