import SwiftUI

/// Colors and controls shared by every screen. Matches the pixel art: chunky shapes, dark outline.
enum Theme {
    static let teal = Color(red: 0.2, green: 0.85, blue: 0.9)
    static let orange = Color(red: 1.0, green: 0.55, blue: 0.25)
    static let gold = Color(red: 1.0, green: 0.82, blue: 0.35)
    static let green = Color(red: 0.35, green: 0.9, blue: 0.55)
    static let red = Color(red: 1.0, green: 0.36, blue: 0.33)
    static let purple = Color(red: 0.75, green: 0.5, blue: 1.0)
    static let blue = Color(red: 0.22, green: 0.55, blue: 0.95)
    static let ink = Color(red: 0.08, green: 0.1, blue: 0.14)
    static let panel = Color(red: 0.1, green: 0.17, blue: 0.23)
    static let backdrop = Color(red: 0.07, green: 0.12, blue: 0.16)

    static func font(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    /// Click sound plus a light tap, for every button.
    @MainActor static func tapFeedback() {
        AudioManager.shared.playSFX(.ui)
        Haptics.ui()
    }
}

/// Chunky button with a darker lower edge that sinks when pressed.
struct GameButtonStyle: ButtonStyle {
    var color: Color = Theme.orange
    var foreground: Color = Theme.ink
    var fontSize: CGFloat = 16
    var horizontalPadding: CGFloat = 20
    var minHeight: CGFloat = 44

    static var secondary: GameButtonStyle {
        GameButtonStyle(color: Color(red: 0.25, green: 0.35, blue: 0.43), foreground: .white)
    }

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let sink: CGFloat = configuration.isPressed ? 3 : 0
        return configuration.label
            .font(Theme.font(fontSize, .heavy))
            .foregroundStyle(foreground)
            .lineLimit(1)
            .minimumScaleFactor(0.65)
            .padding(.horizontal, horizontalPadding)
            .frame(minHeight: minHeight)
            .background {
                shape.fill(color)
                    .overlay(shape.strokeBorder(.white.opacity(0.22), lineWidth: 1.5))
            }
            .offset(y: sink)
            .background {
                shape.fill(color).overlay(shape.fill(.black.opacity(0.38))).offset(y: 4)
            }
            .padding(.bottom, 4)
            .contentShape(Rectangle())
    }
}

/// Square icon button, 44 pt so it meets the minimum touch target.
struct IconButton: View {
    let systemName: String
    let label: LocalizedStringKey
    var dimmed = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(Theme.font(16))
                .foregroundStyle(.white.opacity(dimmed ? 0.45 : 1))
                .frame(width: 44, height: 44)
                .hudPanel()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

extension View {
    /// Small translucent chrome over gameplay.
    func hudPanel(cornerRadius: CGFloat = 12) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return background(Theme.ink.opacity(0.74), in: shape)
            .overlay(shape.strokeBorder(.white.opacity(0.14), lineWidth: 1.5))
    }

    /// Pop-ups are laid out for iPhone; draw them larger on iPad so they don't look lost.
    func tabletScale() -> some View {
        scaleEffect(UIDevice.current.userInterfaceIdiom == .pad ? 1.5 : 1)
    }

    /// Modal card.
    func cardPanel(accent: Color = Theme.teal, cornerRadius: CGFloat = 18) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return background(Theme.panel, in: shape)
            .overlay(shape.strokeBorder(accent.opacity(0.7), lineWidth: 2.5))
            .shadow(color: .black.opacity(0.45), radius: 18, y: 8)
    }
}

/// Pixel-art image scaled without smoothing.
struct PixelImage: View {
    let name: String
    var height: CGFloat

    init(_ name: String, height: CGFloat) {
        self.name = name
        self.height = height
    }

    var body: some View {
        Image(name)
            .resizable()
            .interpolation(.none)
            .scaledToFit()
            .frame(height: height)
            .accessibilityHidden(true)
    }
}
